# ===========================================================================
# Case Study Gruppe 30 — Shiny App
# Logistikplanung: LKW-Bedarf je Produktionswerk und Kalenderwoche
# ===========================================================================

library(shiny)
library(shinydashboard)
library(data.table)
library(ggplot2)
library(lubridate)
library(DT)
library(scales)

# ---------------------------------------------------------------------------
# Daten laden
# ---------------------------------------------------------------------------
BASE <- "Data"

final_dt <- tryCatch(
  fread("Additional_Files/Finaler_Datensatz_Gruppe_30.csv", showProgress = FALSE),
  error = function(e) stop("Finaler_Datensatz_Gruppe_30.csv nicht gefunden. Bitte zuerst Case_Study_Gruppe_30.Rmd ausführen.")
)

final_dt[, Zulassung   := as.Date(Zulassung)]
final_dt[, Lieferdatum := as.Date(Lieferdatum)]
final_dt[, KW_Label    := paste0(Jahr, "-KW", sprintf("%02d", KW))]

# Vorberechnete LKW-Tabelle je Werk, KW und Tag
lkw_kw_werk <- final_dt[, .(
  Anzahl_Fahrzeuge = .N,
  Anzahl_LKW       = ceiling(.N / 8),
  Nicht_lieferbar  = sum(!Lieferung_moeglich, na.rm = TRUE)
), by = .(Werk, KW_Label, Jahr, KW)]
setorder(lkw_kw_werk, Jahr, KW, Werk)

lkw_tag_werk <- final_dt[, .(
  Anzahl_Fahrzeuge = .N,
  Anzahl_LKW       = ceiling(.N / 8),
  Nicht_lieferbar  = sum(!Lieferung_moeglich, na.rm = TRUE)
), by = .(Werk, Lieferdatum, KW_Label, Jahr, KW)]
setorder(lkw_tag_werk, Lieferdatum, Werk)

alle_werke <- sort(unique(final_dt$Werk))
alle_kw    <- unique(lkw_kw_werk[order(Jahr, KW), KW_Label])

# ---------------------------------------------------------------------------
# Deep-Blue Farbpalette (Unternehmensfarbe)
# ---------------------------------------------------------------------------
DEEP_BLUE   <- "#003366"
LIGHT_BLUE  <- "#336699"
ACCENT_BLUE <- "#004080"
SILVER      <- "#C0C0C0"

werk_farben <- c(
  "O11" = "#003366",
  "O12" = "#336699",
  "O21" = "#001a33",
  "O22" = "#004d99"
)

# ---------------------------------------------------------------------------
# UI
# ---------------------------------------------------------------------------
ui <- dashboardPage(
  skin = "blue",

  dashboardHeader(
    title = tags$span(
      style = "font-family: 'Georgia', serif; font-weight: bold; color: white;",
      "Logistikplanung – Gruppe 30"
    ),
    titleWidth = 320
  ),

  dashboardSidebar(
    width = 260,
    tags$style(HTML(paste0("
      .main-sidebar { background-color: ", DEEP_BLUE, "; }
      .sidebar-menu li a { font-family: 'Arial', sans-serif; color: #cce0ff; }
      .sidebar-menu li a:hover { background-color: #004080; color: white; }
    "))),

    sidebarMenu(
      menuItem("Wochenübersicht",  tabName = "weekly",  icon = icon("truck")),
      menuItem("Tagesdetail",      tabName = "daily",   icon = icon("calendar-day")),
      menuItem("Datensatz",        tabName = "data",    icon = icon("table"))
    ),

    hr(),
    tags$div(
      style = "padding: 10px 15px; color: #cce0ff; font-family: Arial;",
      tags$b("Werke auswählen:"),
      checkboxGroupInput(
        inputId  = "werke_sel",
        label    = NULL,
        choices  = alle_werke,
        selected = alle_werke
      )
    )
  ),

  dashboardBody(
    tags$head(tags$style(HTML(paste0("
      body, .content-wrapper { background-color: #f0f4f8; font-family: 'Arial', sans-serif; }
      .box { border-top: 3px solid ", DEEP_BLUE, "; }
      .box-header { background-color: ", DEEP_BLUE, "; color: white; }
      .box-title { color: white !important; font-family: 'Georgia', serif; }
      h3 { color: ", DEEP_BLUE, "; font-family: 'Georgia', serif; }
      .info-box { min-height: 70px; }
      .info-box-icon { background-color: ", DEEP_BLUE, " !important; }
    ")))),

    tabItems(

      # ---- Tab 1: Wochenübersicht ----
      tabItem(tabName = "weekly",
        fluidRow(
          infoBoxOutput("box_fahrzeuge", width = 3),
          infoBoxOutput("box_lkw",       width = 3),
          infoBoxOutput("box_kw_count",  width = 3),
          infoBoxOutput("box_nicht_lief",width = 3)
        ),
        fluidRow(
          box(
            title = "LKW-Bedarf je Kalenderwoche und Werk",
            width = 12, solidHeader = TRUE,
            status = "primary",
            plotOutput("plot_kw", height = "420px"),
            br(),
            tags$p(
              style = "color: #666; font-size: 12px;",
              "Klicken Sie auf eine Kalenderwoche im Diagramm, um die Tagesansicht zu öffnen."
            ),
            selectInput("kw_selected", "Kalenderwoche für Tagesdetail:",
                        choices = alle_kw, selected = alle_kw[1], width = "300px")
          )
        )
      ),

      # ---- Tab 2: Tagesdetail ----
      tabItem(tabName = "daily",
        fluidRow(
          box(
            title = "LKW-Bedarf auf Tagesebene",
            width = 12, solidHeader = TRUE, status = "primary",
            tags$p(
              style = paste0("color:", DEEP_BLUE, "; font-size:14px; font-weight:bold;"),
              textOutput("kw_title")
            ),
            plotOutput("plot_tag", height = "400px")
          )
        ),
        fluidRow(
          box(
            title = "Fahrzeuge mit Lieferproblem",
            width = 12, solidHeader = TRUE, status = "warning",
            tags$p("Fahrzeuge, die nicht rechtzeitig vor dem Zulassungstermin geliefert werden können:"),
            DTOutput("tbl_nicht_lieferbar")
          )
        )
      ),

      # ---- Tab 3: Datensatz ----
      tabItem(tabName = "data",
        fluidRow(
          box(
            title = "Finaler Datensatz",
            width = 12, solidHeader = TRUE, status = "primary",
            tags$p("Dargestellt werden nur die für die Logistikplanung relevanten Attribute."),
            DTOutput("tbl_final")
          )
        )
      )
    )
  )
)

# ---------------------------------------------------------------------------
# Server
# ---------------------------------------------------------------------------
server <- function(input, output, session) {

  # Gefilterte Daten nach Werkauswahl
  dt_filtered <- reactive({
    final_dt[Werk %in% input$werke_sel]
  })

  lkw_kw_filtered <- reactive({
    lkw_kw_werk[Werk %in% input$werke_sel]
  })

  lkw_tag_filtered <- reactive({
    lkw_tag_werk[Werk %in% input$werke_sel & KW_Label == input$kw_selected]
  })

  # Info Boxes
  output$box_fahrzeuge <- renderInfoBox({
    infoBox("Fahrzeuge", comma(nrow(dt_filtered())),
            icon = icon("car"), color = "blue", fill = TRUE)
  })
  output$box_lkw <- renderInfoBox({
    infoBox("LKW gesamt", comma(ceiling(nrow(dt_filtered()) / 8)),
            icon = icon("truck"), color = "blue", fill = TRUE)
  })
  output$box_kw_count <- renderInfoBox({
    infoBox("Kalenderwochen", length(unique(dt_filtered()$KW_Label)),
            icon = icon("calendar"), color = "blue", fill = TRUE)
  })
  output$box_nicht_lief <- renderInfoBox({
    n <- sum(!dt_filtered()$Lieferung_moeglich, na.rm = TRUE)
    infoBox("Nicht lieferbar", comma(n),
            icon = icon("exclamation-triangle"),
            color = if (n > 0) "red" else "green", fill = TRUE)
  })

  # Plot: LKW je Kalenderwoche
  output$plot_kw <- renderPlot({
    dt <- lkw_kw_filtered()
    if (nrow(dt) == 0) return(NULL)

    # Zeige maximal 52 Kalenderwochen (letzten oder ersten)
    kw_show <- unique(dt[order(Jahr, KW), KW_Label])
    kw_show <- tail(kw_show, 52)
    dt <- dt[KW_Label %in% kw_show]

    ggplot(dt, aes(x = KW_Label, y = Anzahl_LKW, fill = Werk)) +
      geom_col(position = "dodge", width = 0.7) +
      geom_hline(yintercept = 0, color = "grey50") +
      scale_fill_manual(values = werk_farben[names(werk_farben) %in% input$werke_sel]) +
      scale_y_continuous(labels = comma, expand = expansion(mult = c(0, 0.1))) +
      labs(
        x     = "Kalenderwoche",
        y     = "Anzahl LKW",
        fill  = "Werk",
        title = "Benötigte LKW je Kalenderwoche und Produktionswerk"
      ) +
      theme_minimal(base_size = 12) +
      theme(
        axis.text.x      = element_text(angle = 60, hjust = 1, size = 8),
        plot.title       = element_text(color = DEEP_BLUE, face = "bold", size = 14),
        legend.position  = "top",
        panel.grid.major.x = element_blank()
      )
  })

  # KW-Titel für Tagesdetail
  output$kw_title <- renderText({
    paste("Tagesansicht für", input$kw_selected)
  })

  # Plot: LKW je Tag in ausgewählter KW
  output$plot_tag <- renderPlot({
    dt <- lkw_tag_filtered()
    if (nrow(dt) == 0) {
      return(ggplot() +
               annotate("text", x = 0.5, y = 0.5,
                        label = "Keine Daten für diese Auswahl",
                        size = 6, color = "grey50") +
               theme_void())
    }

    dt[, Tag_Label := format(Lieferdatum, "%a\n%d.%m.")]

    ggplot(dt, aes(x = Tag_Label, y = Anzahl_LKW, fill = Werk)) +
      geom_col(position = "dodge", width = 0.6) +
      scale_fill_manual(values = werk_farben[names(werk_farben) %in% input$werke_sel]) +
      scale_y_continuous(labels = comma, expand = expansion(mult = c(0, 0.1))) +
      labs(
        x     = "Liefertag",
        y     = "Anzahl LKW",
        fill  = "Werk",
        title = paste("Täglicher LKW-Bedarf –", input$kw_selected)
      ) +
      theme_minimal(base_size = 13) +
      theme(
        plot.title      = element_text(color = DEEP_BLUE, face = "bold"),
        legend.position = "top",
        panel.grid.major.x = element_blank()
      )
  })

  # Tabelle: nicht lieferbare Fahrzeuge in ausgewählter KW
  output$tbl_nicht_lieferbar <- renderDT({
    dt <- dt_filtered()[KW_Label == input$kw_selected & !Lieferung_moeglich,
                        .(id_fahrzeug, Werk, Zulassung, Lieferdatum,
                          Gemeinden, Postleitzahl, Lieferdauer)]
    datatable(
      dt,
      rownames  = FALSE,
      options   = list(pageLength = 10, scrollX = TRUE),
      caption   = "Fahrzeuge, die nicht rechtzeitig geliefert werden können"
    )
  })

  # Tabelle: finaler Datensatz
  output$tbl_final <- renderDT({
    dt <- dt_filtered()[, .(
      Fahrzeug_ID   = id_fahrzeug,
      Werk,
      Zulassung,
      Gemeinde      = Gemeinden,
      PLZ           = Postleitzahl,
      Lieferdauer,
      Lieferdatum,
      KW            = KW_Label,
      Anzahl_LKW    = ceiling(1 / 8),   # Platzhalter je Zeile
      Lieferbar     = Lieferung_moeglich
    )]
    datatable(
      dt,
      rownames = FALSE,
      filter   = "top",
      options  = list(pageLength = 15, scrollX = TRUE)
    )
  })
}

# ---------------------------------------------------------------------------
shinyApp(ui = ui, server = server)
