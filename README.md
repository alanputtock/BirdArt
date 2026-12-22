# Bird Art

Tracking down and celebrating the amazing street art of
[Steve McCracken](https://www.stevemccrackenart.com/artist-bio), mapped from geotagged phone
photos using R and OpenStreetMap.

**[Open the map](https://alanputtock.github.io/BirdArt/)**, or open `docs/index.html` on your computer.

## How the map was made

**1. Collecting the photos.** Street art was photographed on a mobile phone around Devon between
January 2025 and December 2026. The phone saves the date and GPS position inside each photo. Of 48
photos, 45 had a location and were mapped.

**2. Extracting the locations.** A script in R, a free programming language, read the date,
coordinates and GPS accuracy from each photo. Each photo was also labelled by eye with the type of
bird, and repeat photos of the same artwork were noted. The positions were converted to the British
National Grid (EPSG:27700) so that distances could be measured in metres.

**3. Heatmap.** Kernel density estimation spreads each photo's influence smoothly over the
surrounding area (a Gaussian curve with a 250 m bandwidth) and adds the results together on a 20 m
grid. Darker blue means more photos per square kilometre.

**4. Clusters.** A method called DBSCAN grouped photos that were close together, looking for at least
3 photos within 300 m of each other. It doesn't need to be told how many clusters to expect, and it
leaves isolated photos ungrouped. It found five clusters, the largest being 22 photos in central
Exeter. The analysis was repeated with distances from 150 to 500 m, and with repeat photos removed,
to see how much the results depended on those choices
([results](output/cluster_sensitivity.csv)).

**5. Interactive map.** The results were combined using Leaflet, an open-source mapping tool, over an
OpenStreetMap background. The map is a single web page hosted free on GitHub Pages. The photos on it
are reduced copies with their hidden phone data removed.

**Limitations.** The map shows where art was *photographed*, not everywhere it exists, so it partly
reflects where the photographer went. Phone GPS was typically accurate to about 5-25 m. The smaller
clusters contain only 3 or 4 photos and change with the distance chosen, so they are less certain
than the central Exeter one.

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

## Share online with GitHub Pages

1. Push this folder to a GitHub repository. `.gitignore` keeps the original photos out.
2. In Settings > Pages, choose "Deploy from a branch", then `main` and `/docs`.

The map shows exact photo locations and dates. Check you are happy with that before publishing.
Background map: © OpenStreetMap contributors, style by Humanitarian OpenStreetMap Team,
hosted by OpenStreetMap France.
