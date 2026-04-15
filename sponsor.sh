#!/bin/bash
#

USAGE="Usage: $(basename "$0") <package> <user> <branch> <last-version> [-- extra dpkg-buildpackage args]

Sponsor a package upload by cloning, checking out the contributor's branch,
and building a source package.

Arguments:
  package        Source package name to clone
  user           Launchpad username of the contributor
  branch         Branch name to check out, either as-is or without the
                 leading ubuntu/ prefix
  last-version   Last version in Ubuntu, passed as -v<version> to
                 dpkg-buildpackage so the .changes file includes all
                 changelog entries since that version

Any arguments after '--' are passed to dpkg-buildpackage."

if [ $# -lt 4 ]; then
    echo "$USAGE" >&2
    exit 1
fi

package="$1"
user="$2"
branch="$3"
last_version="$4"
shift 4

# Skip past '--' separator if present
if [ "$1" = "--" ]; then
    shift
fi

set -e

git ubuntu clone "$package"
cd "$package"
git ubuntu remote add "$user"

remote_branch="$user/$branch"
if ! git show-ref --verify --quiet "refs/remotes/$remote_branch"; then
    remote_branch="$user/ubuntu/$branch"
fi

if ! git show-ref --verify --quiet "refs/remotes/$remote_branch"; then
    echo "Could not find contributor branch. Tried '$user/$branch' and '$user/ubuntu/$branch'." >&2
    exit 1
fi

git checkout -b "$branch" "$remote_branch"

# Download the upstream orig tarball if not already present
if ! ls ../"${package}"_*.orig.tar.* &>/dev/null; then
    echo "No upstream tarball found, downloading with uscan..."
    uscan --download-current-version --destdir=..
fi

# Include the orig tarball (-sa) if the upstream version changed,
# otherwise exclude it (-sd) since it's already in the archive.
current_version="$(dpkg-parsechangelog -S Version)"
current_upstream="${current_version%-*}"
last_upstream="${last_version%-*}"
if [ "$current_upstream" != "$last_upstream" ]; then
    echo "New upstream version ($current_upstream vs $last_upstream), including orig tarball."
    include_orig="-sa"
else
    echo "Same upstream version ($current_upstream), excluding orig tarball."
    include_orig="-sd"
fi

dpkg-buildpackage $(git ubuntu prepare-upload args) -d -S -v"$last_version" "$include_orig" "$@"
