# Spotify Song Explorer: What Makes a Song Popular?

![R](https://img.shields.io/badge/R-4.x-276DC3) ![Shiny](https://img.shields.io/badge/Shiny-dashboard-1DB954?style=flat) ![License](https://img.shields.io/badge/license-MIT-green)

An interactive **R Shiny** dashboard over about 26,000 Spotify tracks. It asks whether measurable audio features (danceability, energy, tempo, loudness and so on) explain how popular a song becomes.

**Short answer: they barely do.** Every feature correlates with popularity at |r| ≤ 0.15, and all ten together explain only **7%** of the variation. The same features separate *genres* very cleanly, though, so they describe style well but say little about success.

<p align="center"><img src="screenshots/overview.png" width="90%" alt="Dashboard overview tab"></p>

---

## Features

- **7 tabs:** overview, genre comparison, feature explorer, correlations & regression model, trends over time, track finder, conclusions
- **Global filters** for genre, release year, popularity range and free-text artist/track search, applied to every chart at once from a single reactive source
- **Interactive charts** (plotly) with hover tooltips and image export
- **Brush-to-select** on the scatter plot, which lists the selected songs in a table
- **Multiple regression** of popularity on all ten audio features, with standardised coefficients and R²
- **CSV download** of whatever is currently filtered, and one-click reset

| | |
|---|---|
| <img src="screenshots/genres.png" alt="Genre comparison tab"> | <img src="screenshots/insights.png" alt="Correlations and model tab"> |
| <img src="screenshots/explorer.png" alt="Feature explorer with brushing"> | <img src="screenshots/trends.png" alt="Trends over time tab"> |

---

## Findings

1. **Audio features barely predict popularity.** Correlations range from −0.151 (duration) to +0.098 (acousticness), and tempo sits at 0.002. A combined linear model reaches R² ≈ 0.07.
2. **They identify genre very well.** Rap's median speechiness is ~0.17 against 0.05–0.08 elsewhere. Rock is the least danceable (~0.51 vs 0.65–0.74), and EDM is the only genre with meaningful instrumentalness.
3. **Songs got shorter and less positive after 2010.** Mean duration fell from ~4.2 to ~3.2 minutes and valence declined in all six genres. Loudness rose sharply through the 1990s (~−11 dB → ~−7 dB, the "loudness war") and then plateaued.
4. **Data caveats.** About 3,000 tracks have popularity exactly 0. Older years are a survivorship sample (only songs still on current playlists). Track volume is heavily skewed to 2019.

---

## Run it

```bash
git clone https://github.com/sanjayk305/spotify-shiny-dashboard.git
cd spotify-shiny-dashboard
Rscript install.R                       # once
Rscript -e 'shiny::runApp()'            # downloads + cleans the data on first launch
```

`prep.R` downloads the raw data (32,833 rows), removes duplicate songs that appear on several playlists, parses release years, and keeps 26,227 tracks × 17 columns released 1960–2020. It runs automatically the first time the app starts.

## Files

```
app.R        the dashboard: UI (7 tabs) and server (reactive filtering, 9 plots, model, tables)
prep.R       data download and cleaning → spotify_clean.rds
install.R    package installer
screenshots/ images used in this README
```

## Data

[TidyTuesday, 21 January 2020](https://github.com/rfordatascience/tidytuesday/tree/main/data/2020/2020-01-21). The data was collected from the Spotify Web API with the `spotifyr` package by Charlie Thompson, Josiah Parry, Donal Phipps and Tom Wolff. *Popularity* is Spotify's 0–100 score based on recent plays at collection time, and *genre* comes from the playlist a track was found on.

**Stack:** R · Shiny · shinydashboard · ggplot2 · plotly · dplyr/tidyr · DT

---

Built by **Sanjay Krishnan** ([LinkedIn](https://www.linkedin.com/in/sanjay-krishnan-0613b944a/) · [GitHub](https://github.com/sanjayk305)) as part of the MSc Data Science & AI at Queen's University Belfast. MIT licensed.
