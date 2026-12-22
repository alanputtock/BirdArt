# Bird Art

Tracking down and celebrating the amazing street art of
[Steve McCracken](https://www.stevemccrackenart.com/artist-bio), mapped from geotagged phone
photos using R and OpenStreetMap.

**[Open the map](https://alanputtock.github.io/BirdArt/)**, or open `docs/index.html` on your computer.

## Rebuild

Add photos to `Images/`, then run `Rscript run_all.R`, or open `BirdArt.Rproj` and source `run_all.R`.

| Script | Does | Writes |
|---|---|---|
| `R/01_extract.R` | Reads date and GPS from JPG and HEIC files | `data/photos.geojson` |
| `R/02_analyse.R` | Heatmap and clusters | `output/` |
| `R/03_map.R` | Interactive Leaflet map | `docs/index.html` |

Packages: sf, terra, dplyr, dbscan, ggplot2, leaflet, htmlwidgets, htmltools, magick, base64enc, rmarkdown, here.

## Files to edit

- `data/photo_labels.csv`: what each photo shows. Photos of the same piece share an `artwork` name.
- `data/manual_locations.csv`: `file,lat,lon` for photos without GPS.

## Method

- Distances are in metres on the British National Grid (EPSG:27700).
- **Heatmap:** Gaussian kernel density, 250 m bandwidth, in photos per km².
- **Clusters:** DBSCAN, at least 3 photos within 300 m. `output/cluster_sensitivity.csv` shows
  results for other distances, and with repeat photos of the same artwork removed.
- Photos were taken opportunistically, so the map shows where art was *photographed*, not where
  all of it is. Phone GPS here is typically accurate to 5-25 m.

## Share online with GitHub Pages

1. Push this folder to a GitHub repository. `.gitignore` keeps the original photos out.
2. In Settings > Pages, choose "Deploy from a branch", then `main` and `/docs`.

The map shows exact photo locations and dates. Check you are happy with that before publishing.
Background map: © OpenStreetMap contributors, style by Humanitarian OpenStreetMap Team,
hosted by OpenStreetMap France.
