# ---------------------------------------------------------------------------
# Spotify Song Explorer: "What makes a song popular?"
# An interactive R Shiny dashboard over ~26,000 Spotify tracks.
#
# Data: TidyTuesday (2020-01-21), originally collected via the spotifyr package.
# Run with:  shiny::runApp()   (prep.R runs automatically on first launch)
#
# Packages: shiny, shinydashboard, ggplot2, dplyr, tidyr, DT, scales, plotly
# ---------------------------------------------------------------------------

library(shiny)
library(shinydashboard)
library(ggplot2)
library(dplyr)
library(tidyr)
library(DT)
library(scales)
library(plotly)

# ---- Load prepared data ---------------------------------------------------
if (!file.exists("spotify_clean.rds")) {
  message("spotify_clean.rds not found - running prep.R to download and clean the data ...")
  source("prep.R")
}
spotify <- readRDS("spotify_clean.rds")

genre_levels <- levels(spotify$playlist_genre)
year_min <- min(spotify$release_year)
year_max <- max(spotify$release_year)

# Named vector: names are shown to the user, values are the column names.
feature_choices <- c(
  "Danceability"          = "danceability",
  "Energy"                = "energy",
  "Valence (positivity)"  = "valence",
  "Acousticness"          = "acousticness",
  "Speechiness"           = "speechiness",
  "Instrumentalness"      = "instrumentalness",
  "Liveness"              = "liveness",
  "Tempo (BPM)"           = "tempo",
  "Loudness (dB)"         = "loudness",
  "Duration (minutes)"    = "duration_min",
  "Popularity (0-100)"    = "track_popularity"
)

# Turn a column name back into its display label, for axis titles.
feature_label <- function(col) {
  out <- names(feature_choices)[match(col, feature_choices)]
  ifelse(is.na(out), col, out)
}

# A single consistent theme, applied to every plot.
theme_dash <- theme_minimal(base_size = 13) +
  theme(
    plot.title    = element_text(face = "bold", size = 15),
    plot.subtitle = element_text(colour = "grey35"),
    legend.position = "bottom"
  )

genre_palette <- c(
  "EDM"   = "#1DB954", "Latin" = "#E8A33D", "Pop"  = "#3B7DD8",
  "R&B"   = "#B55CC4", "Rap"   = "#E4572E", "Rock" = "#5E6472"
)

# Common polish applied to every plotly chart: a little extra headroom so
# the hover toolbar doesn't sit on top of the chart title, the toolbar only
# appears on hover instead of always being visible, and the plotly logo is
# hidden.
style_plotly <- function(p, margin = list(t = 60)) {
  p %>%
    layout(margin = margin) %>%
    config(displayModeBar = "hover", displaylogo = FALSE)
}

# A little Spotify-style CSS: dark header/sidebar, green accents on
# "primary" boxes, green buttons. Purely cosmetic, added on top of the
# existing shinydashboard "black" skin.
dash_css <- "
  .skin-black .main-header .logo,
  .skin-black .main-header .navbar { background-color: #191414 !important; }
  .skin-black .main-header .logo { color: #ffffff !important; font-weight: 600; }
  .skin-black .main-header .navbar .sidebar-toggle { color: #ffffff; }
  .skin-black .main-sidebar { background-color: #121212; }
  .box.box-solid.box-primary > .box-header {
    background: #1DB954; color: #ffffff;
  }
  .box.box-solid.box-primary { border: 1px solid #1DB954; }
  .box.box-solid.box-info > .box-header {
    background: #191414; color: #ffffff;
  }
  .box.box-solid.box-info { border: 1px solid #191414; }
  .btn-default {
    background-color: #1DB954; color: #ffffff; border-color: #1DB954;
  }
  .btn-default:hover { background-color: #169c46; color: #ffffff; }
"

# ---------------------------------------------------------------------------
# USER INTERFACE
# ---------------------------------------------------------------------------

ui <- dashboardPage(
  skin = "black",

  dashboardHeader(title = "Spotify Song Explorer", titleWidth = 260),

  dashboardSidebar(
    width = 260,
    sidebarMenu(
      id = "tabs",
      menuItem("Overview",             tabName = "overview",    icon = icon("house")),
      menuItem("Genre comparison",     tabName = "genres",      icon = icon("chart-column")),
      menuItem("Feature explorer",     tabName = "explorer",    icon = icon("magnifying-glass-chart")),
      menuItem("Correlations & model", tabName = "insights",    icon = icon("diagram-project")),
      menuItem("Trends over time",     tabName = "trends",      icon = icon("chart-line")),
      menuItem("Track finder",         tabName = "finder",      icon = icon("magnifying-glass")),
      menuItem("Conclusions",          tabName = "conclusions", icon = icon("lightbulb"))
    ),

    tags$hr(),
    tags$p(tags$strong("Filter the data"),
           style = "padding-left:15px; color:#b8c7ce;"),

    # ---- free-text search (applies everywhere) -----------------
    div(style = "padding:0 15px;",
        textInput("search_text", "Search artist or track:",
                  placeholder = "e.g. Dua Lipa")),

    # ---- genre selection ----------------------------------------
    checkboxGroupInput(
      "genre", "Genre:",
      choices  = genre_levels,
      selected = genre_levels
    ),

    # ---- release year range -------------------------------------
    sliderInput(
      "years", "Release year:",
      min = year_min, max = year_max,
      value = c(1990, year_max),
      step = 1, sep = ""
    ),

    # ---- popularity range ---------------------------------------
    sliderInput(
      "popularity", "Popularity score:",
      min = 0, max = 100, value = c(0, 100), step = 5
    ),

    # ---- reset button --------------------------------------------
    div(style = "padding-left:15px;",
        actionButton("reset", "Reset all filters", icon = icon("rotate-left"))),
    tags$br(),

    # ---- download the filtered data ------------------------------
    div(style = "padding-left:15px;",
        downloadButton("download_csv", "Download filtered data (CSV)")),
    tags$br()
  ),

  dashboardBody(
    tags$head(tags$style(HTML(dash_css))),
    tabItems(

      # ------------------------------------------------------------------
      # TAB 1: OVERVIEW
      # ------------------------------------------------------------------
      tabItem(
        tabName = "overview",
        h2("What makes a song popular?"),
        box(
          width = 12, status = "primary",
          p("This dashboard explores the audio characteristics of about
             26,000 songs available on Spotify, and asks whether measurable
             features such as danceability, energy and tempo relate to how
             popular a track becomes."),
          p(tags$strong("How to use it:"), " the filters in the left-hand
             sidebar apply to every chart in the dashboard, including the
             search box. Narrow the genres, release years or popularity
             range, or search for an artist or track, and all figures
             update immediately. Charts are interactive: hover for exact
             values, and use the camera icon in the top-right of any chart
             to download it as an image. The tabs move from a broad summary,
             through genre comparisons, feature relationships and a
             combined model, to how music has changed over time."),
          p(tags$strong("Data source:"), " TidyTuesday project (21 January
             2020), originally collected from the Spotify API via the
             spotifyr R package.")
        ),

        # ---- REACTIVE SUMMARY OUTPUT (value boxes) ----------------------
        fluidRow(
          valueBoxOutput("vb_tracks", width = 3),
          valueBoxOutput("vb_popularity", width = 3),
          valueBoxOutput("vb_topgenre", width = 3),
          valueBoxOutput("vb_topartist", width = 3)
        ),

        fluidRow(
          box(
            title = "Tracks by genre", width = 6, status = "primary",
            solidHeader = TRUE,
            plotlyOutput("plot_genre_count", height = 320)
          ),
          box(
            title = "Distribution of popularity scores", width = 6,
            status = "primary", solidHeader = TRUE,
            plotlyOutput("plot_pop_hist", height = 320)
          )
        ),

        # ---- REACTIVE TEXT SUMMARY --------------------------------------
        fluidRow(
          box(
            title = "Summary of current selection", width = 12,
            status = "info", solidHeader = TRUE,
            textOutput("summary_text")
          )
        )
      ),

      # ------------------------------------------------------------------
      # TAB 2: GENRE COMPARISON
      # ------------------------------------------------------------------
      tabItem(
        tabName = "genres",
        h2("Comparing audio features across genres"),
        box(
          width = 12, status = "primary",
          p("Choose an audio feature to see how its distribution differs
             between genres. The boxes show the middle 50% of songs, the line
             inside each box is the median, and the whiskers extend to the
             bulk of the remaining data. Hover over any chart for exact
             figures.")
        ),
        fluidRow(
          box(
            width = 4, status = "warning", solidHeader = TRUE,
            title = "Choose a feature",
            # ---- feature selector --------------------------------------------------
            selectInput(
              "feature_box", "Audio feature:",
              choices = feature_choices, selected = "energy"
            ),
            checkboxInput("show_points",
                          "Overlay a sample of individual tracks", FALSE)
          ),
          box(
            width = 8, status = "primary", solidHeader = TRUE,
            title = "Distribution by genre",
            plotlyOutput("plot_box", height = 420)
          )
        ),
        fluidRow(
          box(
            width = 12, status = "primary", solidHeader = TRUE,
            title = "Median value by genre and popularity band",
            plotlyOutput("plot_heat", height = 320)
          )
        )
      ),

      # ------------------------------------------------------------------
      # TAB 3: FEATURE EXPLORER
      # ------------------------------------------------------------------
      tabItem(
        tabName = "explorer",
        h2("Relationships between features"),
        box(
          width = 12, status = "primary",
          p("Plot any two audio features against one another. A trend line is
             fitted for each genre. Drag a rectangle over the chart to list
             the individual songs inside your selection in the table below.")
        ),
        fluidRow(
          box(
            width = 4, status = "warning", solidHeader = TRUE,
            title = "Choose the axes",
            # ---- axis selectors -------------------------------------------
            selectInput("feature_x", "Horizontal axis:",
                        choices = feature_choices, selected = "energy"),
            selectInput("feature_y", "Vertical axis:",
                        choices = feature_choices, selected = "track_popularity"),
            checkboxInput("show_trend", "Show trend lines", TRUE),
            tags$hr(),
            textOutput("corr_text")
          ),
          box(
            width = 8, status = "primary", solidHeader = TRUE,
            title = "Scatter plot (drag to select tracks)",
            plotOutput("plot_scatter", height = 420,
                       brush = brushOpts(id = "scatter_brush"))
          )
        ),
        fluidRow(
          box(
            width = 12, status = "info", solidHeader = TRUE,
            title = "Selected tracks",
            DTOutput("brushed_table")
          )
        )
      ),

      # ------------------------------------------------------------------
      # TAB 4: CORRELATIONS & MODEL
      # ------------------------------------------------------------------
      tabItem(
        tabName = "insights",
        h2("What predicts popularity? A closer look"),
        box(
          width = 12, status = "primary",
          p("The feature explorer tab looks at one pair of features at a
             time. This tab goes further: the heatmap shows how every audio
             feature correlates with every other, including popularity
             itself, and the panel on the right fits a single multiple
             regression of popularity on all audio features together, to
             see whether combining them explains meaningfully more than any
             one feature could on its own.")
        ),
        fluidRow(
          box(
            width = 6, status = "primary", solidHeader = TRUE,
            title = "Correlation matrix",
            plotlyOutput("plot_corr", height = 460)
          ),
          box(
            width = 6, status = "primary", solidHeader = TRUE,
            title = "Combined model: predicting popularity",
            plotlyOutput("plot_coef", height = 380),
            tags$hr(),
            textOutput("model_r2")
          )
        )
      ),

      # ------------------------------------------------------------------
      # TAB 5: TRENDS OVER TIME
      # ------------------------------------------------------------------
      tabItem(
        tabName = "trends",
        h2("How music has changed over time"),
        box(
          width = 12, status = "primary",
          p("Each line shows the average value of the chosen feature for songs
             released in that year. Years with fewer than the chosen number of
             tracks are hidden, because averages based on very few songs are
             unreliable.")
        ),
        fluidRow(
          box(
            width = 4, status = "warning", solidHeader = TRUE,
            title = "Chart options",
            # ---- trend options -------------------------------------------
            selectInput("feature_trend", "Audio feature:",
                        choices = feature_choices, selected = "energy"),
            sliderInput("min_tracks", "Minimum tracks per year:",
                        min = 1, max = 50, value = 10, step = 1)
          ),
          box(
            width = 8, status = "primary", solidHeader = TRUE,
            title = "Average value by release year",
            plotlyOutput("plot_trend", height = 420)
          )
        ),
        fluidRow(
          box(
            width = 12, status = "primary", solidHeader = TRUE,
            title = "Number of tracks released each year",
            plotlyOutput("plot_volume", height = 280)
          )
        )
      ),

      # ------------------------------------------------------------------
      # TAB 6: TRACK FINDER
      # ------------------------------------------------------------------
      tabItem(
        tabName = "finder",
        h2("Find a track"),
        box(
          width = 12, status = "primary",
          p("Every track in the current selection is listed below. Use the
             sidebar search box (or the per-column boxes above the table) to
             look up a song or artist by name, and click a column header to
             sort.")
        ),
        fluidRow(
          box(
            width = 12, status = "info", solidHeader = TRUE,
            title = "All tracks in the current selection",
            DTOutput("finder_table")
          )
        )
      ),

      # ------------------------------------------------------------------
      # TAB 7: CONCLUSIONS
      # ------------------------------------------------------------------
      tabItem(
        tabName = "conclusions",
        h2("Conclusions and recommendations"),
        box(
          width = 12, status = "success", solidHeader = TRUE,
          title = "Key findings",
          tags$ul(
            tags$li(tags$strong("Audio features barely predict popularity."),
                    " Across all ten features, correlations with the popularity
                     score fall between -0.151 and +0.098. Duration is the
                     strongest at -0.151, which still accounts for only about
                     2% of the variation, and tempo is effectively zero at
                     0.002. Whatever drives a track to be played, it is not
                     captured by how the track sounds."),
            tags$li(tags$strong("The same features identify genre very well."),
                    " Rap has a median speechiness of roughly 0.17 against
                     0.05 to 0.08 elsewhere, rock sits at 0.51 danceability
                     against 0.65 to 0.74 for every other genre, and EDM is
                     the only genre with meaningful instrumentalness. These
                     measures describe musical style reliably, even though
                     they say little about commercial success."),
            tags$li(tags$strong("Music has become shorter and less positive
                                 since 2010."),
                    " Mean track duration fell from about 4.2 minutes to
                     between 3.1 and 3.3 minutes, and valence declined across
                     all six genres over the same period. Loudness tells a
                     different story: it rose steeply from about -11 dB in
                     1990 to roughly -7 dB by 2000, then levelled off.")
          ),
          tags$p(style = "margin-top:10px; color:#555;",
                 "See the ", tags$strong("Correlations & model"), " tab for
                  the full correlation matrix and a combined regression
                  model behind these numbers.")
        ),
        box(
          width = 12, status = "success", solidHeader = TRUE,
          title = "Recommendations",
          tags$ul(
            tags$li("Do not treat audio features as a route to a hit. No
                     feature offers enough leverage to justify shaping a track
                     around it, so effort is better spent on playlist
                     placement, marketing and audience building."),
            tags$li("Use these features for the task they suit: classifying
                     tracks by genre and powering recommendation by musical
                     similarity, where the separation between genres is
                     clear."),
            tags$li("If any production choice is worth revisiting, it is
                     length. Duration shows the strongest relationship of the
                     ten, and shorter tracks have steadily become the norm
                     since 2010, though the effect remains modest.")
          )
        ),
        box(
          width = 12, status = "warning", solidHeader = TRUE,
          title = "Limitations",
          tags$ul(
            tags$li("Popularity is a Spotify score reflecting recent play
                     counts at the time of collection, not lifetime sales or
                     cultural significance."),
            tags$li("Genre is taken from the playlist a track was found on,
                     so a song may be labelled differently elsewhere."),
            tags$li("Older songs enter the dataset only if they still appear
                     on a current playlist, so early years are a survivorship
                     sample rather than a representative one."),
            tags$li("All relationships shown are associations; none of them
                     establish cause and effect.")
          )
        )
      )
    )
  )
)

# ---------------------------------------------------------------------------
# SERVER
# ---------------------------------------------------------------------------

server <- function(input, output, session) {

  # ---- REACTIVE 1: the filtered dataset -----------------------------------
  # Every output below depends on this, so the sidebar filters (genre, year,
  # popularity, and free-text search) propagate through the whole dashboard
  # from a single place.
  filtered <- reactive({
    req(input$genre)
    d <- spotify %>%
      filter(
        playlist_genre %in% input$genre,
        release_year   >= input$years[1],
        release_year   <= input$years[2],
        track_popularity >= input$popularity[1],
        track_popularity <= input$popularity[2]
      )

    q <- input$search_text
    if (is.null(q)) q <- ""
    q <- trimws(q)
    if (nzchar(q)) {
      q <- tolower(q)
      d <- d[grepl(q, tolower(d$track_name), fixed = TRUE) |
             grepl(q, tolower(d$track_artist), fixed = TRUE), ]
    }
    d
  })

  # ---- REACTIVE 2: a plotting sample --------------------------------------
  # Scatter plots of ~26,000 points are slow to draw and hard to read, so a
  # random sample is used once and shared by the scatter plot and the
  # brushed-point table.
  scatter_sample <- reactive({
    d <- filtered()
    if (nrow(d) > 4000) d[sample(nrow(d), 4000), ] else d
  })

  # ---- REACTIVE 3: reset button -------------------------------------------
  observeEvent(input$reset, {
    updateCheckboxGroupInput(session, "genre", selected = genre_levels)
    updateSliderInput(session, "years", value = c(1990, year_max))
    updateSliderInput(session, "popularity", value = c(0, 100))
    updateTextInput(session, "search_text", value = "")
  })

  # Helper: stop with a friendly message when filters exclude everything.
  need_rows <- function() {
    validate(need(nrow(filtered()) > 0,
                  "No tracks match the current filters. Try widening them."))
  }

  # ---- Download the currently filtered data as a CSV ----------------------
  output$download_csv <- downloadHandler(
    filename = function() paste0("spotify_filtered_", Sys.Date(), ".csv"),
    content = function(file) {
      write.csv(filtered(), file, row.names = FALSE)
    }
  )

  # ---- REACTIVE SUMMARY OUTPUTS -------------------------------------------
  output$vb_tracks <- renderValueBox({
    valueBox(
      comma(nrow(filtered())), "Tracks selected",
      icon = icon("music"), color = "green"
    )
  })

  output$vb_popularity <- renderValueBox({
    v <- if (nrow(filtered()) > 0) round(mean(filtered()$track_popularity), 1) else 0
    valueBox(v, "Mean popularity score",
             icon = icon("star"), color = "yellow")
  })

  output$vb_topgenre <- renderValueBox({
    d <- filtered()
    lab <- if (nrow(d) > 0) {
      as.character(names(sort(table(droplevels(d$playlist_genre)),
                              decreasing = TRUE))[1])
    } else "-"
    valueBox(lab, "Most common genre",
             icon = icon("compact-disc"), color = "purple")
  })

  output$vb_topartist <- renderValueBox({
    d <- filtered()
    lab <- if (nrow(d) > 0) {
      names(sort(table(d$track_artist), decreasing = TRUE))[1]
    } else "-"
    valueBox(lab, "Most represented artist",
             icon = icon("microphone"), color = "aqua")
  })

  output$summary_text <- renderText({
    d <- filtered()
    if (nrow(d) == 0) {
      return("No tracks match the current filters. Try widening them.")
    }
    paste0(
      "The current selection contains ", comma(nrow(d)), " tracks from ",
      length(unique(d$playlist_genre)), " genre(s), released between ",
      min(d$release_year), " and ", max(d$release_year), ". ",
      "Mean popularity is ", round(mean(d$track_popularity), 1),
      " out of 100, mean energy is ", round(mean(d$energy), 2),
      " and the average track lasts ", round(mean(d$duration_min), 1),
      " minutes. The most represented artist is ",
      names(sort(table(d$track_artist), decreasing = TRUE))[1], "."
    )
  })

  # ---- PLOT 1: tracks by genre --------------------------------------------
  output$plot_genre_count <- renderPlotly({
    need_rows()
    p <- filtered() %>%
      count(playlist_genre) %>%
      ggplot(aes(x = reorder(playlist_genre, n), y = n, fill = playlist_genre,
                 text = paste0(playlist_genre, ": ", comma(n), " tracks"))) +
      geom_col(show.legend = FALSE) +
      coord_flip() +
      scale_fill_manual(values = genre_palette) +
      scale_y_continuous(labels = comma) +
      labs(
        title = "Number of tracks in each genre",
        subtitle = "Based on the current filter selection",
        x = "Genre", y = "Number of tracks"
      ) +
      theme_dash

    ggplotly(p, tooltip = "text") %>% style_plotly()
  })

  # ---- PLOT 2: popularity distribution ------------------------------------
  output$plot_pop_hist <- renderPlotly({
    need_rows()
    d <- filtered()
    m <- mean(d$track_popularity)
    p <- ggplot(d, aes(x = track_popularity)) +
      geom_histogram(binwidth = 5, fill = "#1DB954", colour = "white") +
      geom_vline(xintercept = m, linetype = "dashed", linewidth = 0.8,
                 colour = "grey20") +
      scale_y_continuous(labels = comma) +
      labs(
        title = "How popularity scores are distributed",
        subtitle = paste0("Dashed line marks the mean of the current ",
                          "selection (", round(m, 1), ")"),
        x = "Popularity score (0-100)", y = "Number of tracks"
      ) +
      theme_dash

    ggplotly(p) %>% style_plotly()
  })

  # ---- PLOT 3: boxplot by genre -------------------------------------------
  output$plot_box <- renderPlotly({
    need_rows()
    d <- filtered()
    p <- ggplot(d, aes(x = reorder(playlist_genre, .data[[input$feature_box]]),
                       y = .data[[input$feature_box]],
                       fill = playlist_genre))
    if (isTRUE(input$show_points)) {
      s <- if (nrow(d) > 2000) d[sample(nrow(d), 2000), ] else d
      p <- p + geom_jitter(data = s, width = 0.2, alpha = 0.15,
                           colour = "grey30", size = 0.8)
    }
    p <- p +
      geom_boxplot(alpha = 0.85, outlier.alpha = 0.2, show.legend = FALSE) +
      scale_fill_manual(values = genre_palette) +
      labs(
        title = paste(feature_label(input$feature_box), "by genre"),
        subtitle = "Genres ordered by median value",
        x = "Genre", y = feature_label(input$feature_box)
      ) +
      theme_dash

    ggplotly(p) %>% style_plotly()
  })

  # ---- PLOT 4: heatmap by genre and popularity band -----------------------
  output$plot_heat <- renderPlotly({
    need_rows()
    hd <- filtered() %>%
      group_by(playlist_genre, popularity_band) %>%
      summarise(value = median(.data[[input$feature_box]]),
                n = n(), .groups = "drop") %>%
      filter(n >= 5)

    validate(need(nrow(hd) > 0,
                  "Not enough tracks per cell to display. Try widening the filters."))

    p <- ggplot(hd, aes(x = popularity_band, y = playlist_genre, fill = value,
                        text = paste0(playlist_genre, ", ", popularity_band,
                                      ": ", round(value, 2),
                                      " (n = ", comma(n), ")"))) +
      geom_tile(colour = "white", linewidth = 1) +
      scale_fill_gradient(low = "#EAF6EC", high = "#1DB954",
                          name = feature_label(input$feature_box)) +
      labs(
        title = paste("Median", tolower(feature_label(input$feature_box)),
                      "by genre and popularity band"),
        subtitle = "Cells based on fewer than 5 tracks are omitted",
        x = "Popularity band", y = "Genre"
      ) +
      theme_dash

    ggplotly(p, tooltip = "text") %>% style_plotly()
  })

  # ---- PLOT 5: scatter plot -----------------------------------------------
  # Kept as a static ggplot (rather than plotly) so that the drag-to-select
  # brush below still works.
  output$plot_scatter <- renderPlot({
    need_rows()
    p <- ggplot(scatter_sample(),
                aes(x = .data[[input$feature_x]],
                    y = .data[[input$feature_y]],
                    colour = playlist_genre)) +
      geom_point(alpha = 0.35, size = 1.4)
    if (isTRUE(input$show_trend)) {
      p <- p + geom_smooth(method = "lm", se = FALSE, linewidth = 1)
    }
    p +
      scale_colour_manual(values = genre_palette, name = "Genre") +
      labs(
        title = paste(feature_label(input$feature_y), "against",
                      feature_label(input$feature_x)),
        subtitle = "Random sample of the current selection; drag to select tracks",
        x = feature_label(input$feature_x),
        y = feature_label(input$feature_y)
      ) +
      theme_dash
  })

  # ---- Correlation, updating with the chosen axes -------------------------
  output$corr_text <- renderText({
    d <- filtered()
    if (nrow(d) < 3 || input$feature_x == input$feature_y) {
      return("Choose two different features to see their correlation.")
    }
    r <- cor(d[[input$feature_x]], d[[input$feature_y]],
             use = "complete.obs")
    strength <- if (abs(r) < 0.1) "essentially no" else
      if (abs(r) < 0.3) "a weak" else
        if (abs(r) < 0.5) "a moderate" else "a strong"
    paste0("Correlation: r = ", round(r, 3),
           " -- ", strength, " linear relationship.")
  })

  # ---- Brushed points table -----------------------------------------------
  output$brushed_table <- renderDT({
    sel <- brushedPoints(scatter_sample(), input$scatter_brush,
                         xvar = input$feature_x, yvar = input$feature_y)
    if (nrow(sel) == 0) {
      return(datatable(
        data.frame(Message = "Drag a rectangle on the scatter plot to list tracks here."),
        rownames = FALSE, options = list(dom = "t")
      ))
    }
    sel %>%
      select(Track = track_name, Artist = track_artist,
             Genre = playlist_genre, Year = release_year,
             Popularity = track_popularity) %>%
      arrange(desc(Popularity)) %>%
      datatable(rownames = FALSE,
                options = list(pageLength = 5, scrollX = TRUE))
  })

  # ---- Combined popularity model (used by both insights outputs) ----------
  pop_model <- reactive({
    d <- filtered()
    validate(need(nrow(d) >= 20,
                  "Not enough tracks in the current selection to fit a reliable model (need at least 20)."))
    predictors <- setdiff(unname(feature_choices), "track_popularity")
    d <- d %>% mutate(across(all_of(predictors), ~ as.numeric(scale(.x))))
    form <- as.formula(paste("track_popularity ~", paste(predictors, collapse = " + ")))
    lm(form, data = d)
  })

  # ---- PLOT 6: full correlation matrix ------------------------------------
  output$plot_corr <- renderPlotly({
    need_rows()
    d <- filtered()
    validate(need(nrow(d) >= 5, "Not enough tracks to compute correlations."))

    cols <- unname(feature_choices)
    cm <- cor(d[cols], use = "complete.obs")
    labs_ <- feature_label(colnames(cm))
    dimnames(cm) <- list(labs_, labs_)

    cm_df <- as.data.frame(cm) %>%
      mutate(row = factor(rownames(cm), levels = labs_)) %>%
      pivot_longer(-row, names_to = "col", values_to = "r") %>%
      mutate(col = factor(col, levels = labs_))

    p <- ggplot(cm_df, aes(x = col, y = row, fill = r,
                           text = paste0(row, " vs ", col, ": r = ",
                                         round(r, 2)))) +
      geom_tile(colour = "white") +
      scale_fill_gradient2(low = "#E4572E", mid = "white", high = "#1DB954",
                           midpoint = 0, limits = c(-1, 1), name = "r") +
      labs(title = "Correlation between all audio features",
           subtitle = "Includes popularity itself, for reference",
           x = NULL, y = NULL) +
      theme_dash +
      theme(axis.text.x = element_text(angle = 45, hjust = 1))

    ggplotly(p, tooltip = "text") %>%
      style_plotly(margin = list(t = 60, b = 90, l = 90))
  })

  # ---- PLOT 7: coefficients from the combined model -----------------------
  output$plot_coef <- renderPlotly({
    fit <- pop_model()
    co <- summary(fit)$coefficients
    co_df <- data.frame(
      term     = rownames(co),
      estimate = co[, "Estimate"],
      se       = co[, "Std. Error"],
      stringsAsFactors = FALSE
    ) %>%
      filter(term != "(Intercept)") %>%
      mutate(
        label = feature_label(term),
        lower = estimate - 1.96 * se,
        upper = estimate + 1.96 * se
      ) %>%
      arrange(estimate)
    co_df$label <- factor(co_df$label, levels = co_df$label)

    p <- ggplot(co_df, aes(y = label,
                           text = paste0(label, ": ", round(estimate, 2),
                                         " (95% CI ", round(lower, 2), " to ",
                                         round(upper, 2), ")"))) +
      geom_vline(xintercept = 0, colour = "grey60") +
      geom_segment(aes(x = lower, xend = upper, y = label, yend = label),
                  colour = "grey40", linewidth = 0.6) +
      geom_point(aes(x = estimate), size = 3, colour = "#1DB954") +
      labs(title = "Effect on popularity (others held constant)",
           subtitle = "Standardised coefficients +/- 95% CI",
           x = "Change in popularity per 1 SD increase", y = NULL) +
      theme_dash

    ggplotly(p, tooltip = "text") %>% style_plotly()
  })

  output$model_r2 <- renderText({
    fit <- pop_model()
    predictors <- setdiff(unname(feature_choices), "track_popularity")
    r2  <- summary(fit)$r.squared
    ar2 <- summary(fit)$adj.r.squared
    paste0(
      "Together, all ", length(predictors), " audio features explain about ",
      round(r2 * 100, 1), "% of the variation in popularity (R-squared = ",
      round(r2, 3), ", adjusted R-squared = ", round(ar2, 3),
      ") for the current selection -- confirming that even combined, these ",
      "features leave most of what drives a track's popularity unexplained."
    )
  })

  # ---- PLOT 8: trend over time --------------------------------------------
  output$plot_trend <- renderPlotly({
    need_rows()
    trend <- filtered() %>%
      group_by(release_year, playlist_genre) %>%
      summarise(value = mean(.data[[input$feature_trend]]),
                n = n(), .groups = "drop") %>%
      filter(n >= input$min_tracks)

    validate(need(nrow(trend) > 0,
                  "No years have enough tracks. Lower the minimum, or widen the filters."))

    # group = genre keeps one line per genre (the per-point tooltip text would
    # otherwise split every point into its own group and drop the lines)
    p <- ggplot(trend, aes(x = release_year, y = value, colour = playlist_genre,
                           group = playlist_genre,
                           text = paste0(playlist_genre, ", ", release_year,
                                         ": ", round(value, 2)))) +
      geom_line(linewidth = 1) +
      geom_point(size = 1.6) +
      scale_colour_manual(values = genre_palette, name = "Genre") +
      labs(
        title = paste("Average", tolower(feature_label(input$feature_trend)),
                      "by release year"),
        subtitle = paste("Years with at least", input$min_tracks,
                         "tracks in the selection"),
        x = "Release year", y = paste("Mean", tolower(feature_label(input$feature_trend)))
      ) +
      theme_dash

    ggplotly(p, tooltip = "text") %>% style_plotly()
  })

  # ---- PLOT 9: release volume ---------------------------------------------
  output$plot_volume <- renderPlotly({
    need_rows()
    p <- filtered() %>%
      count(release_year, playlist_genre) %>%
      ggplot(aes(x = release_year, y = n, fill = playlist_genre,
                text = paste0(playlist_genre, ", ", release_year, ": ",
                              comma(n), " tracks"))) +
      geom_col() +
      scale_fill_manual(values = genre_palette, name = "Genre") +
      scale_y_continuous(labels = comma) +
      labs(
        title = "Tracks in the dataset by release year",
        subtitle = "Useful context: averages from sparse years are less reliable",
        x = "Release year", y = "Number of tracks"
      ) +
      theme_dash

    ggplotly(p, tooltip = "text") %>% style_plotly()
  })

  # ---- Track finder table --------------------------------------------------
  output$finder_table <- renderDT({
    need_rows()
    filtered() %>%
      transmute(
        Track = track_name,
        Artist = track_artist,
        Genre = playlist_genre,
        Year = release_year,
        Popularity = track_popularity,
        `Duration (min)` = round(duration_min, 2),
        Danceability = round(danceability, 2),
        Energy = round(energy, 2),
        Valence = round(valence, 2)
      ) %>%
      arrange(desc(Popularity)) %>%
      datatable(rownames = FALSE, filter = "top",
                options = list(pageLength = 10, scrollX = TRUE))
  })
}

shinyApp(ui, server)
