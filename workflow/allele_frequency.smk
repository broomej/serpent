AF = config
TEMP_DIR = f"{AF['outdir']}/temp/af"
COUNT_PREFIX = f"{TEMP_DIR}/counts"

rule prepare_af:
    resources:
        **AF.get("resources", {}).get("prepare_af", {})
    container: AF["r_image"]
    input:
        fam=AF["fam"],
        covar=AF["covar"],
        bim=AF["bim"],
    output:
        keep=temp(f"{TEMP_DIR}/samples.keep"),
        bim=temp(f"{TEMP_DIR}/unique.bim"),
    params:
        covar_names=AF["covar_names"],
        missing_pheno=AF["missing_pheno"],
        model=AF["model"],
        allow_no_sex=AF.get("allow_no_sex", False),
    script: "scripts/prepare_af.R"

rule count_af:
    resources:
        **AF.get("resources", {}).get("count_af", {})
    container: AF["plink_image"]
    input:
        bed=AF["bed"],
        fam=AF["fam"],
        bim=rules.prepare_af.output.bim,
        keep=rules.prepare_af.output.keep,
    output: temp(f"{COUNT_PREFIX}.frqx")
    log: f"{AF['outdir']}/logs/plink_af.log"
    params:
        out=COUNT_PREFIX,
    shell:
        """
        plink --bed {input.bed:q} --bim {input.bim:q} --fam {input.fam:q} \
            --keep {input.keep:q} --nonfounders --keep-allele-order --freqx --out {params.out:q}
        mv {params.out:q}.log {log:q}
        """

rule align_af:
    resources:
        **AF.get("resources", {}).get("align_af", {})
    container: AF["r_image"]
    input:
        assoc=AF["assoc"],
        bim=AF["bim"],
        counts=rules.count_af.output,
    output: f"{AF['outdir']}/results/variant/af.tsv"
    script: "scripts/align_af.R"
