#!/usr/bin/env bash
set -euo pipefail

# Optional: run from specified folder. If not provided, defaults to searching under ../tests.
if [[ $# -ge 1 && ( "$1" == "-h" || "$1" == "--help" ) ]]; then
  echo "Usage: $(basename "$0") [folder]"
  echo "If folder is provided, tests will be run only in that directory."
  exit 0
fi

if [[ $# -ge 1 ]]; then
  TEST_ROOT="$1"
else
  TEST_ROOT="tests"
fi

# Operator-only plans. Keep caches and generated files out of the checkout.
repo="$(cd "$(dirname "$0")/.." && pwd -P)"
root="$(cd "$repo/$TEST_ROOT" && pwd -P)"
case "$root" in
  "$repo/tests"|"$repo/tests/"*) ;;
  *) echo "Expected a directory under tests/" >&2; exit 2 ;;
esac
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
cd "$repo"
tar --exclude=.terraform --exclude=.terragrunt-cache --exclude='*.tfstate*' \
  --exclude=node_modules --exclude='*.tfplan' -cf - modules tests | tar -xf - -C "$scratch"
TEST_ROOT_ABS="$scratch/${root#"$repo/"}"

# Find Terraform modules in the test root
find "$TEST_ROOT_ABS" \
  -type d -name ".terragrunt-cache" -prune -o \
  -type f -name "main.tf" -print \
| xargs -I{} dirname {} \
| sort -u \
| while read -r dir; do

    echo "======================================"
    echo "Processing Terraform in: $dir"
    echo "======================================"

    (
        cd "$dir"

        echo "Running terraform init..."
        terraform init -input=false

        echo "Running terraform plan..."
        terraform plan -input=false

    )

done

echo "All Terraform plans completed successfully."
