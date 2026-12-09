library(data.table)

input <- snakemake@input
output <- snakemake@output
params <- snakemake@params

fam <- fread(input$fam, header = FALSE, colClasses = "character")
setnames(fam, c("FID", "IID", "PAT", "MAT", "SEX", "PHENO"))
covars <- fread(input$covar, colClasses = "character")
covar_names <- unlist(params$covar_names)

if (!all(c("FID", "IID", covar_names) %in% names(covars))) {
    stop("Missing ID or requested covariate columns in ", input$covar)
}
if (anyDuplicated(fam[, .(FID, IID)]) || anyDuplicated(covars[, .(FID, IID)])) {
    stop("Duplicate FID/IID pairs in the GWAS sample inputs")
}

phenotype <- suppressWarnings(as.numeric(fam$PHENO))
eligible <- is.finite(phenotype) & phenotype != as.numeric(params$missing_pheno)
if (params$model == "logistic") {
    eligible <- eligible & phenotype %in% c(1, 2)
}
if (!params$allow_no_sex) {
    eligible <- eligible & fam$SEX %in% c("1", "2")
}
for (name in covar_names) {
    value <- suppressWarnings(as.numeric(covars[[name]]))
    covars <- covars[is.finite(value) & value != as.numeric(params$missing_pheno)]
}
keep <- merge(fam[eligible, .(FID, IID)], covars[, .(FID, IID)], by = c("FID", "IID"))
if (!nrow(keep)) {
    stop("No samples with a usable phenotype and the requested GWAS covariates")
}
fwrite(keep, output$keep, sep = "\t", col.names = FALSE)

# PLINK's frequency output has no position column. Give each BIM row a unique
# ID for counting only, without changing its order or touching the genotypes.
bim <- fread(input$bim, header = FALSE, colClasses = "character")
bim[, V2 := paste0("af_", seq_len(.N))]
fwrite(bim, output$bim, sep = "\t", col.names = FALSE, quote = FALSE)
