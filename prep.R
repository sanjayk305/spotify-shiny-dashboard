# ---------------------------------------------------------------------------
# prep.R : download and prepare the Spotify song dataset (run once)
#
# Data source:
#   R for Data Science TidyTuesday project, week 2020-01-21.
#   Originally collected via the spotifyr package by Charlie Thompson,
#   Josiah Parry, Donal Phipps and Tom Wolff.
#   https://github.com/rfordatascience/tidytuesday/tree/main/data/2020/2020-01-21
# ---------------------------------------------------------------------------

library(readr)
library(dplyr)

url <- paste0(
  "https://raw.githubusercontent.com/rfordatascience/tidytuesday/",
  "main/data/2020/2020-01-21/spotify_songs.csv"
)

message("Downloading data ...")
raw <- readr::read_csv(url, show_col_types = FALSE)

message("Rows downloaded: ", nrow(raw), " | Columns: ", ncol(raw))


spotify <- raw %>%
  # 1. one row per song (the same track appears on several playlists)
  distinct(track_name, track_artist, .keep_all = TRUE) %>%
  mutate(
    # 2. release year from dates stored as YYYY, YYYY-MM or YYYY-MM-DD
    release_year = suppressWarnings(
      as.integer(substr(track_album_release_date, 1, 4))
    ),
    # 3. duration in minutes
    duration_min = duration_ms / 60000,
    # 4. readable genre labels
    playlist_genre = factor(
      playlist_genre,
      levels = c("edm", "latin", "pop", "r&b", "rap", "rock"),
      labels = c("EDM", "Latin", "Pop", "R&B", "Rap", "Rock")
    )
  ) %>%
  # 5. drop rows that can't be placed in time or genre
  filter(
    !is.na(release_year),
    !is.na(track_popularity),
    !is.na(playlist_genre),
    release_year >= 1960,
    release_year <= 2020
  ) %>%
  mutate(
    # 6. popularity bands for the genre heatmap
    popularity_band = cut(
      track_popularity,
      breaks = c(-1, 25, 50, 75, 100),
      labels = c("Low (0-25)", "Moderate (26-50)",
                 "High (51-75)", "Very high (76-100)")
    )
  ) %>%
  select(
    track_name, track_artist, track_popularity, popularity_band,
    playlist_genre, playlist_subgenre,
    release_year, duration_min,
    danceability, energy, valence, acousticness,
    speechiness, instrumentalness, liveness, tempo, loudness
  )

message("Rows after preparation: ", nrow(spotify))
message("Columns retained: ", ncol(spotify))

saveRDS(spotify, "spotify_clean.rds")
message("Saved spotify_clean.rds")

# sanity check
print(summary(spotify$track_popularity))
print(table(spotify$playlist_genre))
print(range(spotify$release_year))
