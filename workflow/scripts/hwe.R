logcon <- file(snakemake@log[[1]], open = "wt")
sink(logcon)
sink(logcon, type = "message")

input <- snakemake@input
output <- snakemake@output
params <- snakemake@params

library(SeqVarTools)
library(dplyr)
library(magrittr)
gds <- seqOpen(input$gds_fn)

if ("sample_id" %in% names(input)) {
    seqSetFilter(gds, sample.id = readRDS(input$sample_id))
}
if ((seqGetData(gds, "sample.id") %>% length()) == 0) {
    stop("No samples selected")
}

if (params$isSNV) {
    seqSetFilter(gds, variant.sel = isSNV(gds, params$biallelic))
} else if (params$biallelic) {
    warning("isSNV is FALSE but biallelic is TRUE and will be ignored")
}
if ("variant_id" %in% names(input)) {
    seqSetFilter(gds, variant.id = readRDS(input$variant_id), action = "intersect")
}
if ((seqGetData(gds, "variant.id") %>% length()) == 0) {
    stop("No variants selected")
}

if ("seed" %in% names(params)) {
    set.seed(params[["seed"]])
}

arguments <- params$hwe_args
arguments$gdsobj <- gds
arguments$parallel <- as.numeric(snakemake@threads)

arguments$permute <- TRUE
hwe_pmt <- do.call(hwe, arguments) %>% arrange(p)

arguments$permute <- FALSE
hwe <- do.call(hwe, arguments) %>%
    arrange(p) %>%
    mutate(id = as.character(variant.id))
hwe$p_perm <- hwe_pmt$p
saveRDS(hwe, output[[1]])
