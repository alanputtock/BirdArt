# Rebuild everything: Rscript run_all.R
for (s in c("01_extract", "02_analyse", "03_map"))
  source(here::here("R", paste0(s, ".R")), local = new.env())
