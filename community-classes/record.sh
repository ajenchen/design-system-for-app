#!/bin/bash
# Records the apps in this folder. This Mac needs Xcode 27 with the simulators of iOS 27, and no network.
cd "$(dirname "$0")" && exec bash node_modules/@qijenchen/app-design-system/tools/on-mac.sh --pack
