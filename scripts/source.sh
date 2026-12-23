#!/usr/bin/env bash
# Fetch the kernel source tree.

set -euo pipefail
# shellcheck source=scripts/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

WORKSPACE=${WORKSPACE:?WORKSPACE must be set}
KERNEL_DIR="${WORKSPACE}/android-kernel"

group "Cloning kernel source"
info "${KERNEL_SOURCE} @ ${KERNEL_SOURCE_BRANCH}"

ref_exists "$KERNEL_SOURCE" "$KERNEL_SOURCE_BRANCH" \
	|| die "branch/tag '${KERNEL_SOURCE_BRANCH}' does not exist in ${KERNEL_SOURCE}"

git_clone_ref "$KERNEL_SOURCE" "$KERNEL_SOURCE_BRANCH" "$KERNEL_DIR" true

# Some LineageOS GKI trees (e.g. oneplus_sm8650) contain symlinks to a sibling
# *-modules repository (such as ../sm8650-modules) referenced directly from
# Kconfig. Clone it next to android-kernel when those links are dangling.
if [ -L "${KERNEL_DIR}/drivers/base/kernelFwUpdate" ] && [ ! -e "${KERNEL_DIR}/drivers/base/kernelFwUpdate" ]; then
	_link_target=$(readlink "${KERNEL_DIR}/drivers/base/kernelFwUpdate" || true)
	if [[ "$_link_target" =~ \.\./\.\./\.\./([^/]+)/ ]]; then
		_sibling_dir=${BASH_REMATCH[1]}
		_modules_repo="${KERNEL_SOURCE%.git}-modules"
		if ref_exists "$_modules_repo" "$KERNEL_SOURCE_BRANCH"; then
			info "cloning sibling modules repo ${_modules_repo} @ ${KERNEL_SOURCE_BRANCH} -> ${_sibling_dir}"
			git_clone_ref "$_modules_repo" "$KERNEL_SOURCE_BRANCH" "${WORKSPACE}/${_sibling_dir}" true
		else
			warn "dangling symlink target '${_link_target}' detected, but ${_modules_repo} @ ${KERNEL_SOURCE_BRANCH} was not found"
		fi
	fi
fi

KVER=$(kernel_version "$KERNEL_DIR") \
	|| die "could not read VERSION/PATCHLEVEL from ${KERNEL_DIR}/Makefile -- is this a kernel tree?"
COMMIT_SHA=$(git -C "$KERNEL_DIR" rev-parse --short HEAD 2>/dev/null || echo "unknown")

export_env KERNEL_VERSION "$KVER"
export_env KERNEL_DIR "$KERNEL_DIR"
export_env KERNEL_COMMIT_SHA "$COMMIT_SHA"
ok "kernel source ready (Linux ${KVER}, commit ${COMMIT_SHA})"
summary "| Kernel | \`${KERNEL_SOURCE##*/}\` @ \`${KERNEL_SOURCE_BRANCH}\` (\`${COMMIT_SHA}\`, Linux ${KVER}) |"

# LOCALVERSION is used purely to decorate artifact names.
if is_true "${ADD_LOCALVERSION_TO_FILENAME:-false}" && [ -f "${KERNEL_DIR}/localversion" ]; then
	export_env LOCALVERSION "$(cat "${KERNEL_DIR}/localversion")"
else
	export_env LOCALVERSION ""
fi
endgroup
