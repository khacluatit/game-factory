#!/bin/bash
# Soát cú pháp shader Metal trên Linux bằng clang và một lớp giả (không thay được máy Mac).
mkdir -p /tmp/msl; cp "$(dirname "$0")/shim.h" /tmp/msl; cd "$(dirname "$0")/../.."; python3 - <<'P'
import re
s=open('Sources/Ink3DShaders.swift').read(); s=s[s.index('"""')+3:s.rindex('"""')]
s=s.replace('#include <metal_stdlib>','#include "shim.h"').replace('using namespace metal;','')
s=re.sub(r'\[\[.*?\]\]','',s); s=re.sub(r'\bfloat([234])\(',r'mk\1(',s)
for w in('vertex','fragment','device'): s=re.sub(r'\b'+w+r'\b(?=\s)','',s)
s=re.sub(r'\bconstant\b','const',s); open('/tmp/msl/a.cpp','w').write(s)
P
clang++ -std=c++17 -fsyntax-only -Wno-everything -cl-single-precision-constant /tmp/msl/a.cpp 2>&1 | head -${1:-40}
