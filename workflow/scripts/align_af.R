library(data.table)

input <- snakemake@input

bim <- fread(input$bim, header = FALSE, select = c(2L, 4L),
    colClasses = list(character = 2L, integer = 4L))
setnames(bim, c("SNP", "BP"))
bim[, SLOT := paste0("af_", seq_len(.N))]

counts <- fread(input$counts, colClasses = list(character = c("CHR", "SNP", "A1", "A2")))
setnames(counts, "SNP", "SLOT")
counts[, N := `C(HOM A1)` + `C(HET)` + `C(HOM A2)` + `C(HAP A1)` + `C(HAP A2)`]
counts[, AC1 := 2 * `C(HOM A1)` + `C(HET)` + `C(HAP A1)`]
counts[, AC2 := 2 * `C(HOM A2)` + `C(HET)` + `C(HAP A2)`]
variants <- merge(bim[, .(SLOT, SNP, BP)], counts[, .(
    SLOT, CHR, ALLELE1 = A1, ALLELE2 = A2, N, AC1, AC2
)], by = "SLOT", sort = FALSE)
if (nrow(variants) != nrow(bim) || anyDuplicated(counts$SLOT)) {
    stop("PLINK allele counts do not match the original BIM rows")
}

assoc <- fread(input$assoc, select = c("CHR", "SNP", "BP", "A1", "TEST", "NMISS", "P"),
    colClasses = list(character = c("CHR", "SNP", "A1")))
assoc <- assoc[TEST == "ADD" & is.finite(P), .(CHR, SNP, BP, A1, NMISS)]
if (!nrow(assoc)) {
    stop("No successful additive GWAS results in ", input$assoc)
}
assoc[, ROW := seq_len(.N)]
aligned <- merge(assoc, variants, by = c("CHR", "SNP", "BP"),
    sort = FALSE, allow.cartesian = TRUE
)[A1 == ALLELE1 | A1 == ALLELE2]
if (nrow(aligned) != nrow(assoc) || anyDuplicated(aligned$ROW)) {
    stop("GWAS rows cannot be matched one-to-one to the counted BIM alleles")
}
if (any(aligned$N != aligned$NMISS)) {
    stop(sum(aligned$N != aligned$NMISS), " marker sample counts disagree with GWAS NMISS")
}
aligned[, A2 := fifelse(A1 == ALLELE1, ALLELE2, ALLELE1)]
aligned[, A1_CT := fifelse(A1 == ALLELE1, AC1, AC2)]
aligned[, ALLELE_CT := AC1 + AC2]
setorder(aligned, ROW)
fwrite(aligned[, .(CHR, SNP, BP, A1, A2, EAF = A1_CT / ALLELE_CT,
    A1_CT, ALLELE_CT, NMISS)], snakemake@output[[1]], sep = "\t", quote = FALSE)
