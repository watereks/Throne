#!/bin/bash
set -e

rm -rf $DEST
mkdir -p $DEST

#### copy binary ####
cp $GITHUB_WORKSPACE/build/Thronic $DEST

#### copy Thronic.png ####
cp $GITHUB_WORKSPACE/res/public/Thronic.png $DEST

#### copy Core ####
source "$(dirname "$0")/extract_core_artifact.sh"
cp deployment/${DEST_SUFFIX%-system-qt}/ThronicCore $DEST
rm -rf deployment/${DEST_SUFFIX%-system-qt}

# handle debug info
objcopy --only-keep-debug $DEST/Thronic $DEST/Thronic.debug
strip --strip-debug --strip-unneeded $DEST/Thronic
objcopy --add-gnu-debuglink=$DEST/Thronic.debug $DEST/Thronic
