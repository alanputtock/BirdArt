# Heatmap (kernel density) and clusters (DBSCAN), in British National Grid metres
library(here); library(sf); library(dplyr); library(terra); library(dbscan); library(ggplot2)

EPS <- 300        # DBSCAN: neighbours are within this many metres
MIN_PTS <- 3      # DBSCAN: photos needed (including itself) to form a dense spot
BANDWIDTH <- 250  # heatmap: smoothing distance (Gaussian sd), metres

photos <- st_read(here("data/photos.geojson"), quiet = TRUE) |> st_transform(27700)

run_dbscan <- function(x, eps = EPS) {
  cl <- dbscan(st_coordinates(x), eps = eps, minPts = MIN_PTS)$cluster
  sizes <- sort(table(cl[cl > 0]), decreasing = TRUE)   # renumber: 1 = largest
  ifelse(cl == 0, 0L, match(cl, as.integer(names(sizes))))
}
photos$cluster <- run_dbscan(photos)

# ---- Heatmap ----
xy <- st_coordinates(photos)
r <- rast(ext(vect(photos)) + 4 * BANDWIDTH, resolution = 20, crs = "EPSG:27700")
g <- crds(r, na.rm = FALSE)
d <- numeric(nrow(g))
for (i in seq_len(nrow(xy)))
  d <- d + exp(-((g[, 1] - xy[i, 1])^2 + (g[, 2] - xy[i, 2])^2) / (2 * BANDWIDTH^2))
d <- d / (2 * pi * BANDWIDTH^2) * 1e6                    # photos per km2
values(r) <- d
names(r) <- "photos_per_km2"
writeRaster(r, here("output/density.tif"), overwrite = TRUE)

# ---- Cluster outlines and summary ----
hulls <- photos |> filter(cluster > 0) |> group_by(cluster) |>
  summarise(photos = n(), artworks = n_distinct(artwork),
            first = as.Date(min(taken)), last = as.Date(max(taken)),
            subjects = paste(names(sort(table(subject), decreasing = TRUE)), collapse = ", ")) |>
  st_convex_hull()
hulls$area_ha <- round(as.numeric(st_area(hulls)) / 1e4, 2)   # before the drawing margin
write.csv(st_drop_geometry(hulls), here("output/cluster_summary.csv"), row.names = FALSE)
st_write(st_transform(st_buffer(hulls, 60), 4326), here("output/clusters.geojson"),
         delete_dsn = TRUE, quiet = TRUE)
st_write(st_transform(photos, 4326), here("output/photos_clustered.geojson"),
         delete_dsn = TRUE, quiet = TRUE)

# ---- Checks: does the answer depend on the settings, or on repeat photos? ----
works <- photos |> arrange(taken) |> distinct(artwork, .keep_all = TRUE)
check <- bind_rows(lapply(c(150, 200, 300, 400, 500), \(e) bind_rows(
  lapply(list(photos = photos, artworks = works), \(x) {
    cl <- run_dbscan(x, e)
    tibble(eps_m = e, n = nrow(x), clusters = max(cl), unclustered = sum(cl == 0),
           sizes = paste(table(cl[cl > 0]), collapse = "/"))
  }), .id = "points")))
write.csv(check, here("output/cluster_sensitivity.csv"), row.names = FALSE)

knn <- tibble(d = sort(kNNdist(xy, k = MIN_PTS - 1)), i = seq_along(d))
ggsave(here("output/knn_distance.png"), width = 7, height = 4, dpi = 150, bg = "white",
  plot = ggplot(knn, aes(i, d)) + geom_line(linewidth = .8, colour = "#1c5cab") +
    geom_hline(yintercept = EPS, linetype = 2, colour = "grey40") +
    annotate("text", x = 1, y = EPS * 1.25, label = paste0("eps = ", EPS, " m"), hjust = 0) +
    scale_y_log10() + theme_minimal() +
    labs(x = "Photos, ordered by distance", y = "Distance to 2nd-nearest photo (m, log scale)",
         title = "Choosing the DBSCAN distance"))
print(st_drop_geometry(hulls)); print(as.data.frame(check))
