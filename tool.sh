# Shared by up.sh and down.sh: reads "<cloud> [pulumi]" into $cloud, $tool, $dir and $state.
cloud=${1:-} tool=${2:-terraform}
case $tool in
  terraform) state=.state/$cloud ;;
  pulumi) state=.state/$cloud-pulumi ;;
  *) cloud= ;;
esac
dir=$tool/$cloud
[ -n "$cloud" ] && [ -d "$dir" ] || { echo "usage: $0 <$(ls terraform | paste -sd'|' -)> [pulumi]" >&2; exit 2; }
if [ "$tool" = pulumi ]; then
  command -v pulumi >/dev/null || { echo "install Pulumi first" >&2; exit 2; }
  # Pulumi asks for a passphrase to encrypt secrets in local state. This program has none, so it is empty.
  export PULUMI_CONFIG_PASSPHRASE=${PULUMI_CONFIG_PASSPHRASE-}
else
  TF=${TF:-$(command -v terraform || command -v tofu || true)}
  [ -n "$TF" ] || { echo "install Terraform or OpenTofu first" >&2; exit 2; }
fi
