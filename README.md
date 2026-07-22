# Vehicle Supply-Chain Data Analysis & Logistics Dashboard

A data-analytics case study in **R** that processes a large automotive
supply-chain dataset end to end — from raw, inconsistent source files through
multi-stage data-quality filtering, joins, and feature engineering, to an
interactive **Shiny dashboard** for delivery / truck-logistics planning.

> TU Berlin — *Introduction to Data Analysis (IDA)*, WiSe 2025/26. Team project.

---

## What it does

Starting from **~3.2 million vehicles** across two OEMs and four vehicle types,
the pipeline determines which vehicles are **fault-free across the entire
supply chain** and plans their delivery logistics for the upcoming year.

### 1. Data quality — three-stage error filtering
A vehicle is kept only if it is fault-free on **all three levels** of the
production chain:

```
Single parts (T01–T40)  →  Components (K1–K7)  →  Vehicles (OEM1 / OEM2)
```

| Stage | Vehicles remaining |
|------:|-------------------:|
| 0. Raw input | 3,204,104 |
| 1. Vehicle level | 2,884,008 |
| 2. Component level | 1,463,416 |
| 3. Part level (final) | 308,136 |

### 2. Messy-data handling
Raw part files arrive in **non-standardised formats** (backspace-, pipe-, and
backslash-separated). These are normalised into clean TSVs before processing.

### 3. Joins, feature engineering & logistics
- Joins the fault-free vehicles with **registrations (2015)**, **municipality
  geodata** (postal code / coordinates) and **OEM plant locations**.
- Derives **delivery duration** (from postal code), **delivery date** (with
  weekend / no-Sunday-long-haul rules), **ISO calendar week**, and **truck
  demand** (max. 8 vehicles per truck).

### 4. Reporting & interactive dashboard
- Reproducible **R Markdown** report (`Case_Study_Gruppe_30.Rmd`) with `ggplot2`
  charts and formatted tables.
- Interactive **Shiny dashboard** (`Case_Study_App_30.R`) to explore truck
  demand per plant and calendar week.

---

## Tech stack

`R` · `data.table` · `dplyr` · `lubridate` · `stringr` · `ggplot2` · `plotly` ·
`shiny` · `shinydashboard` · `DT` · `knitr` / `kableExtra` · R Markdown

## Repository contents

| File | Description |
|------|-------------|
| `Case_Study_Gruppe_30.Rmd` | Main analysis: filtering, joins, logistics, reporting |
| `Allgemeine_Aufgaben_Gruppe_30.Rmd` | Supporting tasks (e.g. logistics-delay analysis) |
| `Case_Study_App_30.R` | Interactive Shiny dashboard |
| `*.html` | Pre-rendered reports (viewable without running the code) |
| `Case_Study_Gruppe_30.Rproj` | RStudio project file |

> **Note:** the raw and processed datasets (several GB) are **not** included in
> this repository. The pre-rendered `.html` reports show the full results and
> figures without needing the data.

## Running it

```r
# 1. Render the report (requires the source data in ./Data)
rmarkdown::render("Case_Study_Gruppe_30.Rmd")

# 2. Launch the interactive dashboard (requires the final dataset)
shiny::runApp("Case_Study_App_30.R")
```
