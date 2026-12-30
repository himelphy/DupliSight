# 1. AUTOMATIC DEPENDENCY MANAGEMENT
required_packages <- c("shiny", "readxl", "stringdist", "DT", "dplyr", "openxlsx", "bslib")
new_packages <- required_packages[!(required_packages %in% installed.packages()[,"Package"])]

if(length(new_packages)) {
  message("Installing missing packages: ", paste(new_packages, collapse = ", "))
  install.packages(new_packages, dependencies = TRUE)
}

library(shiny)
library(readxl)
library(stringdist)
library(DT)
library(dplyr)
library(openxlsx)
library(bslib)

# 2. TEXT NORMALIZATION HELPER
normalize_title <- function(x) {
  x <- as.character(x)
  x <- gsub("\u00a0", " ", x, fixed = TRUE)   # Convert non-breaking spaces (NBSP) to regular spaces
  x <- gsub("[[:space:]]+", " ", x)           # Collapse multiple spaces, tabs, and newlines
  x <- trimws(x)                              # Trim leading/trailing whitespace
  x <- tolower(x)                             # Lowercase
  x <- sub("[[:punct:]]+$", "", x)            # Strip trailing punctuation (e.g., period)
  x
}

# 3. UI SECTION
ui <- page_sidebar(
  theme = bs_theme(version = 5, bootswatch = "flatly", primary = "#2C3E50"),
  
  # Title left-aligned, customized icon, and made larger
  title = span(tagList(icon("copy"), " DupliSight: Identify and Remove Duplicates"), 
               style = "text-align: left; font-size: 28px; font-weight: bold;"),
  
  sidebar = sidebar(
    width = 340,
    bg = "#f8f9fa",
    
    tags$h6("1. Upload & Arrange Data", class = "fw-bold mt-2"),
    fileInput("file", NULL, accept = c(".xlsx")),
    
    uiOutput("col_selector"),
    
    # Alphabetical Sorting Option
    checkboxInput("sort_alphabetical", "Sort titles alphabetically", value = FALSE),
    
    tags$h6("2. Similarity Sensitivity", class = "fw-bold mt-3"),
    sliderInput("threshold", "Threshold Score", 
                min = 0.7, max = 1.0, value = 0.9, step = 0.05),
    helpText("1.0: Exact match | 0.9: Recommended | 0.8: Aggressive", class = "text-muted"),
    
    # Detect Duplicate Action Button
    actionButton("detect_btn", "Detect Duplicates", icon = icon("wand-magic-sparkles"), 
                 class = "btn-primary w-100 mb-3 mt-2 text-white", 
                 style = "font-weight: bold; font-size: 1.1em;"),
    
    hr(),
    
    tags$h6("3. Export Options", class = "fw-bold mt-2"),
    downloadButton("downloadMarked", "Download Marked (Red Highlights)", 
                   class = "btn-danger w-100 mb-2 text-white"),
    downloadButton("downloadClean", "Download Clean (Keep First Only)", 
                   class = "btn-success w-100 text-white")
  ),
  
  navset_card_underline(
    nav_panel("Live Preview", 
              p(class = "text-muted mt-2", "Titles highlighted in red have exact (normalized) or fuzzy duplicates elsewhere in the list. Click 'Detect Duplicates' to run analysis."),
              DTOutput("table")
    ),
    nav_panel("Summary Stats", 
              div(class = "p-3", 
                  verbatimTextOutput("summary")
              )
    ),
    nav_panel("Methodology", 
              div(class = "p-4", style = "max-width: 900px; line-height: 1.7;",
                  h4("How DupliSight Detects Duplicates", class = "text-primary fw-bold"),
                  p("Traditional deduplication relies on 'Exact Matching,' where even a missing comma, a non-breaking space, or a different case (Upper vs Lower) results in missed duplicates. DupliSight combines", tags$b("Text Normalization"), "with", tags$b("Fuzzy Logic"), "to overcome this."),
                  
                  tags$h5("Text Normalization", class = "mt-4 fw-bold"),
                  p("Before comparing titles, DupliSight cleans hidden formatting differences—converting non-breaking spaces to standard spaces, collapsing repeated whitespace, trimming edges, lowercasing text, and stripping trailing punctuation—while preserving your original titles in the exported files."),
                  
                  tags$h5("What is Fuzzy Logic?", class = "mt-4 fw-bold"),
                  p("Fuzzy logic is a form of many-valued logic in which the truth values of variables may be any real number between 0 and 1. In string matching, it allows the app to say: 'These two titles are 95% similar,' rather than just 'Yes' or 'No'."),
                  
                  tags$h5("The Jaro-Winkler Algorithm", class = "mt-4 fw-bold"),
                  p("The core of this app is the Jaro-Winkler similarity algorithm. It calculates the 'distance' between two strings by considering:"),
                  tags$ul(
                    tags$li(tags$b("Character Matches:"), " How many characters the two strings share."),
                    tags$li(tags$b("Transpositions:"), " Characters that are the same but in a slightly different order."),
                    tags$li(tags$b("Prefix Scale:"), " It gives higher scores to strings that match from the beginning, which is common in academic and bibliographic titles.")
                  ),
                  p("By setting the ", tags$b("Threshold Score"), " to 0.9, you are telling the app to flag anything that is at least 90% similar based on these mathematical criteria, in addition to exact matches after normalization.")
              )
    ),
    nav_panel("Credits", 
              div(class = "p-4", style = "line-height: 1.8; font-size: 1.1em;",
                  h4("DupliSight", class = "text-primary fw-bold"),
                  p(class = "text-muted", "A Shiny application in R for identification and removal of duplicate titles"),
                  hr(class = "my-4"),
                  p(tags$b("Prepared by:")),
                  p("Dr. Himel Mondal"),
                  p("Department of Physiology and"),
                  p("Department of Evidence Synthesis"),
                  p("All India Institute of Medical Sciences (AIIMS),"),
                  p("Deoghar, Jharkhand - 814117, India."),
                  p(tags$b("Email: "), tags$a(href="mailto:himel.physiology@aiimsdeoghar.edu.in", "himel.physiology@aiimsdeoghar.edu.in"))
              )
    )
  )
)

# 4. SERVER LOGIC
server <- function(input, output) {
  
  rawData <- reactive({
    req(input$file)
    read_excel(input$file$datapath)
  })
  
  output$col_selector <- renderUI({
    req(rawData())
    selectInput("target_col", "Select Title Column", choices = names(rawData()))
  })
  
  # Process deduplication only when the button is clicked
  processedData <- eventReactive(input$detect_btn, {
    req(input$target_col)
    df <- rawData()
    
    # Conditionally arrange the dataframe alphabetically by the selected column
    if (input$sort_alphabetical) {
      df <- df %>% arrange(!!sym(input$target_col))
    }
    
    # Normalize titles for matching (original text in df stays untouched)
    titles_norm <- normalize_title(df[[input$target_col]])
    
    # Calculate Jaro-Winkler Similarity Matrix + Exact Normalized Matches
    dist_matrix <- stringdistmatrix(titles_norm, titles_norm, method = "jw")
    sim_matrix  <- 1 - as.matrix(dist_matrix)
    exact_mat   <- outer(titles_norm, titles_norm, `==`)
    match_mat   <- (sim_matrix >= input$threshold) | exact_mat
    
    n <- nrow(df)
    is_duplicate <- rep(FALSE, n)
    keep_row <- rep(TRUE, n)
    
    for(i in 1:n) {
      matches <- which(match_mat[i, ])
      matches <- matches[matches != i]
      
      if(length(matches) > 0) {
        is_duplicate[i] <- TRUE
        later_matches <- matches[matches > i]
        if(length(later_matches) > 0) {
          keep_row[later_matches] <- FALSE
        }
      }
    }
    
    df$is_duplicate <- is_duplicate
    df$keep_row <- keep_row
    return(df)
  })
  
  output$summary <- renderPrint({
    req(processedData())
    df <- processedData()
    cat("Records screened total = ", nrow(df), "\n")
    cat("Match found for = ", sum(df$is_duplicate), "\n")
    cat("Deleted entries = ", sum(!df$keep_row), "\n")
    cat("Final kept entries: ", sum(df$keep_row), "\n")
  })
  
  output$table <- renderDT({
    req(processedData())
    df <- processedData()
    
    datatable(df, options = list(
      pageLength = 10,
      lengthMenu = list(c(5, 10, 25, 50, 100, -1), c('5', '10', '25', '50', '100', 'All')),
      dom = 'lrtip'
    )) %>%
      formatStyle(
        input$target_col,
        'is_duplicate',
        backgroundColor = styleEqual(c(TRUE), c('#FFC7CE')),
        color = styleEqual(c(TRUE), c('#9C0006')),
        fontWeight = styleEqual(c(TRUE), c('bold'))
      )
  })
  
  output$downloadMarked <- downloadHandler(
    filename = function() { paste0("DupliSight_Marked_", Sys.Date(), ".xlsx") },
    content = function(file) {
      df <- processedData()
      export_df <- df %>% select(-is_duplicate, -keep_row)
      
      wb <- createWorkbook()
      addWorksheet(wb, "Marked Titles")
      writeData(wb, "Marked Titles", export_df)
      
      dupStyle <- createStyle(fontColour = "#9C0006", fgFill = "#FFC7CE", textDecoration = "bold")
      rows_to_style <- which(df$is_duplicate == TRUE) + 1
      col_to_style <- which(names(export_df) == input$target_col)
      
      if(length(rows_to_style) > 0) {
        addStyle(wb, "Marked Titles", style = dupStyle, rows = rows_to_style, cols = col_to_style)
      }
      saveWorkbook(wb, file, overwrite = TRUE)
    }
  )
  
  output$downloadClean <- downloadHandler(
    filename = function() { paste0("DupliSight_Cleaned_", Sys.Date(), ".xlsx") },
    content = function(file) {
      df <- processedData()
      clean_df <- df %>% 
        filter(keep_row == TRUE) %>% 
        select(-is_duplicate, -keep_row)
      
      write.xlsx(clean_df, file)
    }
  )
}

shinyApp(ui, server)
