logcon <- file(snakemake@log[[1]], open = "wt")
sink(logcon)
sink(logcon, type = "message")

library(SeqArray)
library(SeqVarTools)
library(GENESIS)
input <- snakemake@input
output <- snakemake@output
params <- snakemake@params

n_pcs <- params$n_pcs
vb <- params$variantBlock
sk <- params$scaleKin

pca <- readRDS(input$pca)

gds_path <- input[["gds_fn"]]
if (is.null(gds_path)) {
    gds_path <- input[["gds"]]
}
gds <- seqOpen(gds_path)
if (!is.null(input$variant_id)) {
    seqSetFilter(gds, variant.id = readRDS(input$variant_id))
}
seqData <- SeqVarData(gds)
iterator <- SeqVarBlockIterator(seqData, verbose = params$verbose,
                                variantBlock = vb)

arguments <- params$pcrelate_args
arguments$gdsobj <- iterator
arguments$pcs <- pca$vectors[, seq_len(n_pcs), drop = FALSE]
arguments$training.set <- pca$unrels
arguments$verbose <- params$verbose
if (snakemake@threads > 1) {
    arguments$BPPARAM <- BiocParallel::MulticoreParam(snakemake@threads)
} else {
    arguments$BPPARAM <- BiocParallel::SerialParam()
}

if (!is.null(input$sample_include)) {
    arguments$sample.include <- readRDS(input$sample_include)
}

pcr <- do.call(pcrelate, arguments)
saveRDS(pcr, output$pcr)

pcr_mat <- pcrelateToMatrix(pcr, scaleKin = sk)
saveRDS(pcr_mat, output$grm)
