if [ -n "${BIN_ROOT:-}" ]; then TEARDOWN="$BIN_ROOT/bin/fm-teardown.sh"; ROOT="$BIN_ROOT"; fi
echo "TEARDOWN=$TEARDOWN"

# Build a PR branch with N filler commits + the feature commit, squash-land all of it
# on main, then edit feature.txt on main so content-in-default conflicts.
cap_case() {
  local n=$1 name=$2 case_dir tmp i rc pr_head
  case_dir=$(make_case "$name")
  write_meta "$case_dir" no-mistakes ship
  wt_commit_file "$case_dir" local-parent.txt parent "local parent"
  git -C "$case_dir/wt" push -q origin "HEAD:refs/heads/fm/task-x1"
  git -C "$case_dir/project" fetch -q origin fm/task-x1
  wt_commit_file "$case_dir" feature.txt hello "add feature"
  append_pr_meta_url "$case_dir"
  tmp="$case_dir/_pr"; git clone -q "$case_dir/origin.git" "$tmp"
  for i in $(seq 1 "$n"); do
    printf '%s\n' "$i" > "$tmp/filler-$i.txt"; git -C "$tmp" add "filler-$i.txt"
    git -C "$tmp" -c user.email=t@t -c user.name=t commit -q -m "filler $i"
  done
  printf 'hello\n' > "$tmp/feature.txt"; git -C "$tmp" add feature.txt
  git -C "$tmp" -c user.email=t@t -c user.name=t commit -q -m "add feature"
  git -C "$tmp" push -q origin HEAD:refs/heads/pr-head
  pr_head=$(git -C "$tmp" rev-parse HEAD)
  # squash-land onto main, then edit feature.txt
  git -C "$tmp" checkout -q -B sq origin/main
  git -C "$tmp" merge -q --squash "$pr_head" >/dev/null; git -C "$tmp" -c user.email=t@t -c user.name=t commit -q -m "squash PR"
  printf 'changed\n' > "$tmp/feature.txt"; git -C "$tmp" -c user.email=t@t -c user.name=t commit -qam "followup"
  git -C "$tmp" push -q origin HEAD:main
  git -C "$case_dir/project" fetch -q origin pr-head
  rm -rf "$tmp"
  add_gh_pr_merged_for_head "$case_dir" "$pr_head"
  set +e; run_teardown "$case_dir" > "$case_dir/stdout" 2> "$case_dir/stderr"; rc=$?; set -e
  echo "== $name: PR commits=$((n+1)) teardown_exit=$rc"
  sed 's/^/   stderr: /' "$case_dir/stderr" | head -8
}

# Big merged-in mainline history: M mainline commits merged into PR head (squash flow)
big_mainline_case() {
  local m=$1 case_dir rc pr_head main_head merge_head tmp i start end
  case_dir=$(make_case "big-mainline-$m")
  write_meta "$case_dir" no-mistakes ship
  wt_commit_file "$case_dir" local-parent.txt parent "local parent"
  git -C "$case_dir/wt" push -q origin "HEAD:refs/heads/fm/task-x1"
  git -C "$case_dir/project" fetch -q origin fm/task-x1
  wt_commit_file "$case_dir" feature.txt hello "add feature"
  append_pr_meta_url "$case_dir"
  pr_head=$(land_equivalent_patch_on_origin_branch "$case_dir" pr-head feature.txt hello "add feature")
  tmp="$case_dir/_main"; git clone -q "$case_dir/origin.git" "$tmp"
  for i in $(seq 1 "$m"); do
    printf '%s\n' "$i" > "$tmp/main-$i.txt"; git -C "$tmp" add "main-$i.txt"
    git -C "$tmp" -c user.email=t@t -c user.name=t commit -q -m "main $i"
  done
  git -C "$tmp" push -q origin HEAD:main; main_head=$(git -C "$tmp" rev-parse HEAD); rm -rf "$tmp"
  git -C "$case_dir/wt" fetch -q origin main
  merge_head=$(git -C "$case_dir/wt" commit-tree "$main_head^{tree}" -p "$pr_head" -p "$main_head" -m "merge main")
  git -C "$case_dir/wt" push -q origin "$merge_head:refs/heads/pr-head"
  add_gh_pr_merged_for_head "$case_dir" "$merge_head"
  start=$(date +%s)
  set +e; GIT_TRACE="$case_dir/trace" run_teardown "$case_dir" > "$case_dir/stdout" 2> "$case_dir/stderr"; rc=$?; set -e
  end=$(date +%s)
  echo "== big-mainline: mainline commits merged into PR=$m teardown_exit=$rc seconds=$((end-start)) git_show_calls=$(grep -c 'git show' "$case_dir/trace")"
  grep REFUSED "$case_dir/stderr" | head -3 || true
}
