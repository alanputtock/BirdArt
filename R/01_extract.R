# Read time and GPS position from every photo -> data/photos.geojson
# One small EXIF reader handles JPG and HEIC, so exiftool isn't needed.
library(here); library(sf); library(dplyr)

read_exif <- function(path) {
  out <- list(lat = NA_real_, lon = NA_real_, accuracy_m = NA_real_, taken = NA_character_)
  b <- readBin(path, "raw", file.size(path))
  # EXIF block: "Exif\0\0" followed by a TIFF header (MM\0* or II*\0)
  hits <- grepRaw(as.raw(c(0x45, 0x78, 0x69, 0x66, 0, 0)), b, fixed = TRUE, all = TRUE)
  start <- NA
  for (h in hits) {
    sig <- as.integer(b[h + 6:9])
    if (identical(sig, c(77L, 77L, 0L, 42L)) || identical(sig, c(73L, 73L, 42L, 0L))) {
      start <- h + 6; break
    }
  }
  if (is.na(start)) return(as_tibble(out))
  big <- b[start] == as.raw(77)
  uint <- function(off, n) {               # unsigned integer at TIFF offset
    v <- as.numeric(b[start + off + seq_len(n) - 1])
    sum((if (big) v else rev(v)) * 256^((n - 1):0))
  }
  read_ifd <- function(off) {              # one directory of tags -> named list
    n <- uint(off, 2); tags <- list()
    for (i in seq_len(n)) {
      e <- off + 2 + (i - 1) * 12
      type <- uint(e + 2, 2); cnt <- uint(e + 4, 4)
      size <- c(1, 1, 2, 4, 8, 1, 1, 2, 4, 8, 4, 8)[type]
      if (is.na(size) || !type %in% c(2, 4, 5)) next
      p <- if (size * cnt <= 4) e + 8 else uint(e + 8, 4)
      tags[[as.character(uint(e, 2))]] <- switch(as.character(type),
        "2" = { r <- b[start + p + seq_len(cnt) - 1]; rawToChar(r[r != 0]) },
        "4" = uint(p, 4),
        "5" = sapply(seq_len(cnt) - 1, \(k) uint(p + 8 * k, 4) / uint(p + 8 * k + 4, 4)))
    }
    tags
  }
  main <- read_ifd(uint(4, 4))
  if (!is.null(main[["34665"]])) {
    t <- read_ifd(main[["34665"]])[["36867"]]
    if (!is.null(t)) out$taken <- t
  }
  if (!is.null(main[["34853"]])) {
    g <- read_ifd(main[["34853"]])
    dms <- function(x, ref, neg) sum(x / c(1, 60, 3600)) * if (ref == neg) -1 else 1
    if (length(g[["2"]]) == 3 && length(g[["4"]]) == 3) {
      out$lat <- dms(g[["2"]], g[["1"]], "S")
      out$lon <- dms(g[["4"]], g[["3"]], "W")
    }
    if (!is.null(g[["31"]])) out$accuracy_m <- g[["31"]]
  }
  as_tibble(out)
}

paths <- list.files(here("Images"), pattern = "\\.(jpe?g|heic)$",
                    ignore.case = TRUE, recursive = TRUE, full.names = TRUE)
photos <- bind_rows(lapply(paths, read_exif)) |>
  mutate(file = basename(paths), path = sub(paste0(here(), "/"), "", paths, fixed = TRUE),
         taken = as.POSIXct(taken, format = "%Y:%m:%d %H:%M:%S", tz = "Europe/London"),
         .before = 1)

# Locations typed in by hand fill gaps only
manual <- read.csv(here("data/manual_locations.csv"),
                   colClasses = c("character", "numeric", "numeric"))
m <- match(photos$file, manual$file)
photos <- photos |>
  mutate(source = case_when(!is.na(lat) ~ "photo", !is.na(manual$lat[m]) ~ "manual"),
         lat = coalesce(lat, manual$lat[m]), lon = coalesce(lon, manual$lon[m]))

labels <- read.csv(here("data/photo_labels.csv"), na.strings = "")
photos <- photos |> left_join(labels, by = "file") |>
  mutate(subject = coalesce(subject, "Unlabelled"), artwork = coalesce(artwork, file))

missing <- filter(photos, is.na(lat))
write.csv(select(missing, file, taken), here("output/photos_without_location.csv"), row.names = FALSE)
photos |> filter(!is.na(lat)) |>
  st_as_sf(coords = c("lon", "lat"), crs = 4326) |>
  st_write(here("data/photos.geojson"), delete_dsn = TRUE, quiet = TRUE)
message(nrow(photos), " photos, ", nrow(photos) - nrow(missing), " with a location. Missing: ",
        paste(missing$file, collapse = ", "))
