#!/bin/bash

pushd button; alr build; popd
pushd clserv; alr build; popd
pushd csvtest; alr build; popd
pushd cvar; alr build; popd
pushd bday; alr build; popd
pushd dglogs; alr build; popd
pushd diffint; alr build; popd
pushd dump; alr build; popd
pushd dstruct; alr build; popd
pushd dtypes; alr build; popd
pushd fileio; alr build; popd
pushd frep; alr build; popd
pushd greeter; alr build; popd

pushd hello; alr build; popd
pushd integ; alr build; popd
# pushd interf; alr build; popd
pushd logs; alr build ; popd
pushd meals; alr build; popd
pushd morse; alr build; popd
pushd num; alr build; popd
#pushd pid; alr build; popd
pushd print; alr build ; popd
pushd ptable; alr build ; popd
pushd permute; alr build; popd
pushd revarg; alr build; popd
pushd splitter; alr build; popd
pushd stats; alr build; popd
pushd varname; alr build; popd
pushd vrex; alr build; popd

# books: build, then run its offline tests (a local server stands in for the
# web sites). Test output is copied to ci-logs/books-tests when CI has
# created ci-logs, so the workflow uploads it as an artifact.
books_status=0
pushd books
alr build || books_status=$?
if [[ $books_status -eq 0 ]]; then
  bash tests/run.sh || books_status=$?
fi
if [[ -d ../../ci-logs && -d tests/out ]]; then
  rm -rf ../../ci-logs/books-tests
  cp -a tests/out ../../ci-logs/books-tests
fi
popd
[[ $books_status -eq 0 ]] || exit $books_status
