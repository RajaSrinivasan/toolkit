#!/bin/sh
# codemd: begin segment=buildsh caption="Build script"
echo hello
echo world
# codemd: skipbegin
echo secret-skipped
# codemd: skipend
echo done
# codemd: end

# codemd: begin segment=clean caption="Clean step"
rm -rf tmp
# codemd: end
