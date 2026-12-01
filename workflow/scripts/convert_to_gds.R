logcon <- file(snakemake@log[[1]], open = "wt")
sink(logcon)
sink(logcon, type = "message")

input <- snakemake@input
output <- snakemake@output
params <- snakemake@params

# *.vcf.gz.tbi index files are required by rule vcf_to_gds but they are not
# passed to seqVCF2GDS, so remove them here.
input <- input[!(names(input) == "tbi")]

# The SeqArray functions expect some arguments with dots in their names, but
# that's an illegal character for Snakemake named inputs. Map only the file
# arguments passed to those functions.
input_arg_names <- c(
    vcf_fn = "vcf.fn",
    bcf_fn = "bcf.fn",
    bed_fn = "bed.fn",
    bim_fn = "bim.fn",
    fam_fn = "fam.fn"
)
mapped <- names(input) %in% names(input_arg_names)
names(input)[mapped] <- input_arg_names[names(input)[mapped]]

# Snakemake duplicates elements in input, one set with names, one without.
# Remove unnamed elements
input <- input[names(input) != ""]

vcf_in <- any("vcf.fn" %in% names(input))
bcf_in <- any("bcf.fn" %in% names(input))
bed_in <- any("bed.fn" %in% names(input))
bim_in <- any("bim.fn" %in% names(input))
fam_in <- any("fam.fn" %in% names(input))

if ((vcf_in + any(bed_in, bim_in, fam_in) + bcf_in) > 1) {
    stop("Supply either VCF, BCF, or PLINK bfiles, not a mix.")
}

if (vcf_in) {
    arguments <- params$seqVCF2GDS_args
} else if (bcf_in) {
    arguments <- params$seqBCF2GDS_args
} else if (all(c(bed_in, bim_in, fam_in))) {
    arguments <- params$seqBED2GDS_args
} else {
    stop("Input files must be either VCF, BCF, or PLINK bfiles.")
}

for (name in names(input)) {
    arguments[[name]] <- input[[name]]
}

if (vcf_in) {
    arguments$out.fn <- output[[1]]
    arguments$parallel <- snakemake@threads
    do.call(SeqArray::seqVCF2GDS, arguments)
} else if (bcf_in) {
    arguments$out.fn <- output[[1]]
    do.call(SeqArray::seqBCF2GDS, arguments)
} else if (all(c(bed_in, bim_in, fam_in))) {
    arguments$out.gdsfn <- output[[1]]
    arguments$parallel <- snakemake@threads
    do.call(SeqArray::seqBED2GDS, arguments)
}
