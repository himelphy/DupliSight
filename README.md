
--------------------------------------------
DupliSight: Identify and Remove Duplicates
--------------------------------------------

OVERVIEW

DupliSight is an R Shiny application designed to detect and remove exact or  fuzzy (near-exact) duplicate titles from Excel (.xlsx) datasets using the  Jaro-Winkler string similarity algorithm. This Shiny application helps in duplicate removal for systematic review and meta-analysis.

--------------------------------------------
QUICK START USER GUIDE
--------------------------------------------

1. Upload & Arrange Data
   - Click "Browse..." to upload an Excel (.xlsx) file.
   - Select the column containing the titles/text you want to screen from the 
     "Select Title Column" dropdown.
   - (Optional) Check "Sort titles alphabetically" to group similar titles 
     together before detection.

2. Set Similarity Sensitivity
   - Adjust the "Threshold Score" slider (range: 0.70 to 1.00):
     * 1.00 : Exact match only (case-insensitive).
     * 0.90 : Recommended default (catches minor typos, punctuation, or 
              spacing differences).
     * 0.80 : Aggressive (catches broader variations; review marked results 
              carefully to avoid false positives).

3. Run Analysis
   - Click "Detect Duplicates".
   - Inspect results in the "Live Preview" tab (flagged titles are highlighted 
     in light red with dark red bold text).
   - Check the "Summary Stats" tab for deduplication counts.

4. Export Results
   - Download Marked (Red Highlights): Exports the full original dataset with 
     all detected duplicate entries highlighted in red for manual review.
   - Download Clean (Keep First Only): Exports the deduplicated dataset, 
     retaining only the first occurrence of each duplicate group.

--------------------------------------------------
MEANING OF OUTPUT METRICS (Summary Stats Tab)
--------------------------------------------------

* Records screened total
  The total number of rows (entries) present in your uploaded Excel file.

* Match found for
  The total number of rows that have at least one exact or fuzzy duplicate 
  elsewhere in the dataset (at or above the selected threshold score). Note 
  that this includes both the first occurrence and subsequent matches.

* Deleted entries
  The number of redundant rows removed when generating the "Clean" export. 
  For any group of matching titles, the first occurrence is kept and all 
  subsequent matching rows are counted here.

* Final kept entries
  The number of unique rows remaining in the cleaned dataset after removing 
  duplicates (Records screened total - Deleted entries).

----------------------------------------------------
