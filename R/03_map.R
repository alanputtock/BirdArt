# Interactive map -> docs/index.html (one file: open it, email it, or host it)
library(here); library(sf); library(dplyr); library(terra); library(magick)
library(leaflet); library(htmlwidgets); library(htmltools); library(base64enc)

photos   <- st_read(here("output/photos_clustered.geojson"), quiet = TRUE)
clusters <- st_read(here("output/clusters.geojson"), quiet = TRUE)
density  <- rast(here("output/density.tif"))

CORES <- if (.Platform$OS.type == "windows") 1L else 4L   # photos processed at once

# Small copies of each photo, embedded in the page. image_strip() removes all
# metadata, so the originals' EXIF is never shared.
encode <- function(img, q) paste0("data:image/jpeg;base64,",
  base64encode(image_write(image_strip(img), format = "jpeg", quality = q)))
imgs <- parallel::mclapply(here(photos$path), mc.cores = CORES, FUN = \(p) {
  i <- image_orient(image_read(p))
  d <- image_info(i); k <- min(300 / d$width, 380 / d$height)   # size when enlarged
  c(encode(image_resize(i, "640x640>"), 75),
    encode(image_crop(image_resize(i, "120x120^"), "120x120", gravity = "center"), 75),
    sprintf('width="%.0f" height="%.0f"', d$width * k, d$height * k))
})
photos$big   <- vapply(imgs, `[`, "", 1)
photos$thumb <- vapply(imgs, `[`, "", 2)
photos$size  <- vapply(imgs, `[`, "", 3)

photos <- photos |> mutate(
  date = trimws(format(as.Date(taken), "%e %B %Y")),
  where = ifelse(cluster > 0, paste("Cluster", cluster), "Not in a cluster"),
  popup = sprintf(paste0('<img src="%s" %s alt="%s street art" ',
                         'style="display:block;border-radius:4px"><b>%s</b><br>%s<br>%s'),
                  big, size, subject, subject, date, where))

# Heatmap: one hue, light to dark; fading out where photos are sparse
top <- global(density, "max", na.rm = TRUE)[[1]]
shown <- clamp(density, lower = 0.5, values = FALSE)
shown <- trim(shown)
pal <- colorNumeric(c("#86b6ef00", "#6da7ecb0", "#256abfe0", "#0d366bff"), alpha = TRUE,
                    domain = sqrt(c(0.5, top)), na.color = "transparent")
ticks <- c(1, 5, 10, 20, 40, 80); ticks <- ticks[ticks <= top]

city <- unname(st_bbox(filter(clusters, cluster == 1)))
all  <- unname(st_bbox(photos))

link <- function(text, url) tags$a(text, href = url, target = "_blank", rel = "noopener")
title <- tags$div(style = "max-width:250px",
  tags$div("Bird Art", style = "font-size:20px;font-weight:700;line-height:1.2"),
  tags$div("Tracking down and celebrating the amazing street art of ",
           link("Steve McCracken", "https://www.stevemccrackenart.com/artist-bio")),
  tags$div(style = "margin-top:6px", "Code for map available on ",
           link("GitHub", "https://github.com/alanputtock/BirdArt")))

map <- leaflet(options = leafletOptions(maxZoom = 19), width = "100%", height = "100vh") |>
  # OpenStreetMap-based tiles that need no API key. "muted" is styled below.
  addProviderTiles("OpenStreetMap.HOT", group = "Muted map",
                   options = providerTileOptions(className = "muted")) |>
  addProviderTiles("OpenStreetMap.HOT", group = "Colour map") |>
  addRasterImage(sqrt(shown), colors = pal, opacity = 0.7, group = "Heatmap", maxBytes = 2e7) |>
  addPolygons(data = clusters, group = "Clusters", color = "#0b0b0b", weight = 2,
              dashArray = "5 4", fillOpacity = 0.04, fillColor = "#0b0b0b",
              label = ~sprintf("Cluster %d: %d photos of %d artworks", cluster, photos, artworks),
              popup = ~sprintf("<b>Cluster %d</b><br>%d photos of %d artworks<br>%s",
                               cluster, photos, artworks, subjects)) |>
  addMarkers(data = photos, group = "Photos", popup = ~popup, label = ~paste0(subject, ", ", date),
             icon = ~makeIcon(iconUrl = thumb, iconWidth = 60, iconHeight = 60,
                              iconAnchorX = 30, iconAnchorY = 30, className = "photo"),
             options = markerOptions(alt = "Street art photo"),
             popupOptions = popupOptions(minWidth = 180, maxWidth = 320,
                                         autoPanPaddingTopLeft = c(10, 60), autoPanPaddingBottomRight = c(10, 10)),
             clusterOptions = markerClusterOptions(
               maxClusterRadius = 60, showCoverageOnHover = FALSE,
               iconCreateFunction = JS("function(c){var n=c.getChildCount();
                 return L.divIcon({html:'<div><span>'+n+'</span></div>',iconSize:[52,52],
                   className:'marker-cluster marker-cluster-'+(n<10?'small':'medium')})}"))) |>
  addControl(title, position = "topleft") |>
  addEasyButton(easyButton("<span>All photos</span>", title = "Show every photo", onClick = JS(sprintf(
    "function(b,m){m.fitBounds([[%f,%f],[%f,%f]],{padding:[40,40]})}", all[2], all[1], all[4], all[3])))) |>
  addEasyButton(easyButton("<span>Largest cluster</span>", title = "Zoom to cluster 1, the largest", onClick = JS(sprintf(
    "function(b,m){m.fitBounds([[%f,%f],[%f,%f]])}", city[2], city[1], city[4], city[3])))) |>
  addLegend("bottomright", colors = pal(sqrt(ticks)), labels = ticks, opacity = 0.8,
            title = "Photos per km²", group = "Heatmap") |>
  addLayersControl(baseGroups = c("Muted map", "Colour map"),
                   overlayGroups = c("Photos", "Heatmap", "Clusters"),
                   options = layersControlOptions(collapsed = TRUE)) |>
  addScaleBar("bottomleft", options = scaleBarOptions(imperial = FALSE)) |>
  fitBounds(all[1], all[2], all[3], all[4], options = list(padding = c(40, 40))) |>
  # Hide the caption and buttons while a photo is open, so they don't cover it.
  # Refit once the page has its final size, so the opening view is always right.
  onRender(sprintf("function(){var m=this,c=m.getContainer().classList;
    m.on('popupopen',function(){c.add('viewing')});
    m.on('popupclose',function(){c.remove('viewing')});
    setTimeout(function(){m.invalidateSize();
    m.fitBounds([[%f,%f],[%f,%f]],{padding:[40,40]})},200)}", all[2], all[1], all[4], all[3])) |>
  # The viewport tag makes phones show the page at full size
  prependContent(tags$head(tags$meta(name = "viewport", content = "width=device-width, initial-scale=1")),
                 tags$style(HTML(
    "body{margin:0!important;padding:0!important}
     .leaflet-container{font:13px/1.4 system-ui,sans-serif}
     .muted{filter:grayscale(1) brightness(1.2) contrast(.75)}
     .photo{border-radius:50%;border:2px solid #fff;box-shadow:0 1px 4px rgba(0,0,0,.5);box-sizing:border-box}
     .marker-cluster{border-radius:26px!important}
     .marker-cluster div{width:42px!important;height:42px!important;border-radius:21px!important;
       font-size:15px!important}
     .marker-cluster span{line-height:42px!important}
     .leaflet-top.leaflet-left{transition:opacity .15s}
     .viewing .leaflet-top.leaflet-left{opacity:0;visibility:hidden}
     .easy-button-button{width:auto!important;padding:0 8px!important}")))
map$sizingPolicy <- sizingPolicy(padding = 0, browser.fill = TRUE)

# A single-file page needs pandoc; RStudio includes a copy
if (!rmarkdown::pandoc_available()) {
  p <- Sys.glob("/Applications/RStudio.app/Contents/Resources/app/quarto/bin/tools/*/pandoc")
  p <- p[grepl(if (R.version$arch == "aarch64") "aarch64" else "x86_64", p)]
  if (length(p)) rmarkdown::find_pandoc(dir = dirname(p[1]), cache = FALSE)
}
dir.create(here("docs"), showWarnings = FALSE)
saveWidget(map, here("docs/index.html"), selfcontained = TRUE, title = "Bird Art map")
message("Map written to docs/index.html")
