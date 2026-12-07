# Install the packages the dashboard needs (run once).
pkgs <- c("shiny", "shinydashboard", "ggplot2", "dplyr", "tidyr", "DT",
          "scales", "plotly", "readr")
missing <- setdiff(pkgs, rownames(installed.packages()))
if (length(missing)) install.packages(missing)
