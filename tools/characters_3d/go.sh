# go.sh char out W H az z vh samples step? -- list
ch=$1; out=$2; shift 2; PRE="$1 $2 $3 $4 $5 $6"; shift 6; L=("$@"); for k in 0 1 2 3; do S=(); for ((i=k;i<${#L[@]};i+=4)); do S+=("${L[$i]}"); done; [ ${#S[@]} -gt 0 ] && OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 ${PY:-python} frames.py $ch $out $PRE "${S[@]}" 2>&1 | grep -E "^[a-z]+ [0-9]+ |Error|error|line" & done; wait
