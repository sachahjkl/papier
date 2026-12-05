#!/usr/bin/env bash
# Shortcut: ./build.sh [debug|release] is papiertool build.
# Every other step: ./build/papiertool <command> (help lists them).
cd "$(dirname "$0")" && mkdir -p build && formula build --emit-obj --collection trame=ext/gui_toolkit/src --collection vendor=ext/gui_toolkit/vendor tools/papiertool -o build/papiertool.o && cc -no-pie build/papiertool.o -lm -ldl -lpthread -o build/papiertool && rm -f build/papiertool.o && exec ./build/papiertool build "$@"
