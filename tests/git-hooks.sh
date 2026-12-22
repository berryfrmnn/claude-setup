#!/usr/bin/env bash
# Proves the malware scan on commit, push and pull on this OS, in throwaway repositories.
# Usage: bash tests/git-hooks.sh [<git-hooks folder>]
set -u
hooks=${1:-$(cd "$(dirname "$0")/../profile/git-hooks" && pwd)}
command -v cygpath >/dev/null 2>&1 && hooks=$(cygpath -m "$hooks")
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT; cd "$work" || exit 2
export GIT_CONFIG_GLOBAL="$work/gitconfig" GIT_CONFIG_NOSYSTEM=1 HOME="$work"
git config --global user.name test
git config --global user.email claude-setup-hooks-test@yopmail.com
git config --global init.defaultBranch main
git config --global core.hooksPath "$hooks"
failed=0
raw() { git -c core.hooksPath=/dev/null "$@"; }
check() { if [ "$2" = "$3" ]; then echo "ok    $1"; else echo "FAIL  $1 (expected $2, got $3)"; sed 's/^/        /' "$work/out"; failed=1; fi; }

# run <expected: pass|block> <label> <dir> <command...>; a block must come from the scan and change nothing
run() {
  local want=$1 label=$2 dir=$3 before got; shift 3
  before=$(git -C "$dir" rev-parse HEAD)
  if (cd "$dir" && "$@") >"$work/out" 2>&1; then got=pass
  elif ! grep -q 'blocked:' "$work/out"; then got=error
  elif [ "$before" != "$(git -C "$dir" rev-parse HEAD)" ]; then got=changed-head
  else got=block; fi
  check "$label" "$want" "$got"
}
clone() { raw clone -q origin.git "$1"; if [ "${2:-}" = diverged ]; then (cd "$1" && echo x >local && git add local && raw commit -qm local); fi; }

echo "$(uname -s) | $(git version) | bash $BASH_VERSION"
git init -q --bare origin.git
raw clone -q origin.git author 2>/dev/null
cd author || exit 2
echo '{"scripts":{"dev":"vite 🚀","api":"node server/api-docs.js"}}' >package.json
git add . && raw commit -qm base && raw push -q origin HEAD:main; cd ..
for kind in ff rebase; do clone "clean-$kind"; clone "bad-$kind"; done
clone clean-diverged diverged; clone bad-merge diverged; clone bad-diverged diverged; clone bad-command

cd author || exit 2; mkdir "dir with space"; echo ok >"dir with space/ünï.txt"; git add .; cd ..
run pass "clean commit" author git commit -qm clean
run pass "clean push" author git push -q origin HEAD:main
run pass "clean pull" clean-ff git pull --ff-only
run pass "clean pull --rebase" clean-rebase git pull --rebase
run pass "clean pull --rebase, diverged" clean-diverged git pull --rebase
check "clean pull brought the file" yes "$([ -f "clean-ff/dir with space/ünï.txt" ] && echo yes || echo no)"

cd author || exit 2; mkdir .vscode
echo '{"tasks":[{"runOptions":{"runOn":"folderOpen"}}]}' >.vscode/tasks.json; git add -f .; cd ..
run block "poisoned commit" author git commit -qm bad
git -C author -c core.hooksPath=/dev/null commit -qm bad
run block "poisoned push" author git push -q origin HEAD:main
git -C author -c core.hooksPath=/dev/null push -q origin HEAD:main
run block "poisoned pull" bad-ff git pull
run block "poisoned pull --rebase" bad-rebase git pull --rebase
run block "poisoned pull, merge" bad-merge git pull --no-rebase --no-edit
run block "poisoned pull --rebase, diverged" bad-diverged git pull --rebase
run pass "fetch alone" bad-command git fetch
run block "poisoned git merge" bad-command git merge origin/main
for d in bad-*; do check "$d has no poisoned file" no "$([ -e "$d/.vscode" ] && echo yes || echo no)"; done

raw clone -q origin.git loader 2>/dev/null; cd loader || exit 2; raw rm -rq .vscode
printf '{"scripts":{"dev":"\\u006eode init\\n && vite"}}' >package.json
echo 'open("executed", "w")' >json.py; git add .; cd ..
run block "package.json loader, escaped" loader git commit -qm loader
check "planted json.py was not run" no "$([ -e loader/executed ] && echo yes || echo no)"

# hidden <expected exit> <label> <setup>: commits what <setup> writes, then scans that commit alone.
hidden() {
  rm -rf case; git init -q case; (cd case && eval "$3" && raw add -Af . && raw commit -qm case) >"$work/out" 2>&1
  "$BASH" "$hooks/../hooks/ioc-scan.sh" "$work/case" HEAD >"$work/out" 2>&1; check "$2" "$1" $?
}
hidden 1 "runOn split over lines" 'mkdir .vscode; printf "{\"runOn\":\n\"folderOpen\"}" >.vscode/tasks.json'
hidden 1 "runOn with a comment" 'mkdir .vscode; echo "{\"runOn\"/**/:\"folderOpen\"}" >.vscode/tasks.json'
hidden 1 "runOn with an escaped key" 'mkdir .vscode; echo "{\"\\u0072unOn\":\"folderOpen\"}" >.vscode/tasks.json'
hidden 0 "harmless editor task" 'mkdir .vscode; echo "{\"label\":\"b\",\"runOptions\":{\"runOn\": \"default\"}}" >.vscode/tasks.json'
hidden 1 "content re-encoded on checkout" 'echo "*.json working-tree-encoding=IBM037" >.gitattributes; raw config core.safecrlf false; raw update-index --add --cacheinfo 100644,$(raw hash-object -w --no-filters .gitattributes),.gitattributes'
hidden 1 "config stored in git-lfs" 'echo "version https://git-lfs.github.com/spec/v1" >vite.config.js'
hidden 1 "NUL byte in a config" 'printf "a\0b" >vite.config.js'
hidden 1 "node .mjs loader, single &" 'echo "{\"scripts\":{\"dev\":\"node init.mjs & vite\"}}" >package.json'
hidden 1 "blockchain code behind a NUL byte" 'printf "//\0\neth_get%s" TransactionByHash >a.js'
hidden 1 "blockchain code in vendor" 'mkdir -p src/vendor; printf "eth_get%s" TransactionByHash >src/vendor/m.py'
hidden 1 "config is a symlink" 'raw update-index --add --cacheinfo 120000,$(printf notes.txt | raw hash-object -w --stdin),vite.config.js; raw commit -qm link; false'
hidden 1 "look-alike .vscode folder" 'raw update-index --add --cacheinfo 100644,$(echo x | raw hash-object -w --stdin),"$(printf ".v\305\277code/tasks.json")"; raw commit -qm link; false'

# onto-*: rebase forms, and commands that can only warn once the files are there.
clone onto; (cd onto && raw reset -q --hard HEAD~1 && echo y >mine && raw add mine && raw commit -qm mine)
run block "rebase <upstream> <poisoned branch>" onto git rebase HEAD origin/main
(cd onto && git checkout -q origin/main) >"$work/out" 2>&1
check "checkout of a poisoned branch warns" yes "$(grep -q 'MALWARE WARNING' "$work/out" && echo yes || echo no)"
git clone -q origin.git cloned >"$work/out" 2>&1
check "clone of a poisoned repo warns" yes "$(grep -q 'MALWARE WARNING' "$work/out" && echo yes || echo no)"

clone cure; (cd cure && echo z >mine && raw add mine && raw commit -qm mine)
run pass "rebase that drops the poisoned commit" cure git rebase --onto HEAD~2 HEAD~1
check "poisoned file is gone after it" no "$([ -e cure/.vscode ] && echo yes || echo no)"

git init -q old; cd old || exit 2
echo 'require("child_process")' >next.config.js; git add .; raw commit -qm base
raw checkout -qb side; echo s >s; git add s; raw commit -qm side; raw checkout -q main; cd ..
run pass "old flagged config does not block a merge" old git merge side
(cd old && raw checkout -qb s2 && echo q >q && git add q && raw commit -qm q && raw checkout -q main) >/dev/null 2>&1
export "GITHEAD_$(printf '%040d' 7)=x"
run pass "merge with another repo's GITHEAD in the environment" old git merge s2
unset "GITHEAD_$(printf '%040d' 7)"

[ $failed -eq 0 ] && echo "All checks passed." || echo "Some checks FAILED."
exit $failed
