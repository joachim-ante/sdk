# Command Line Tools for Xcode 27.2 (clang 21.0.0, clang-2100.4.1.1; git 2.54.0) and the macOS
# 27.2 SDK: two packages of the product 142-50405 of Apple's software update catalog
# (https://swscan.apple.com/content/catalogs/others/index-27-26-15-....merged-1.sucatalog,
# which is where a newer one is found). arm64 only, as Apple ships them.
NAME=command-line-tools
VERSION=27.2
KIND=pkg
ARCHIVES="
https://swcdn.apple.com/content/downloads/53/49/142-50405-A_WOBLDDXP4W/wk3d2yw94ir1jieuddcu9b9tffxrb09bq8/CLTools_Executables.pkg fd76ca5e74717a4640c38422199216a1b6c60f7bf740c19254afdf793d3f4a47
https://swcdn.apple.com/content/downloads/53/49/142-50405-A_WOBLDDXP4W/wk3d2yw94ir1jieuddcu9b9tffxrb09bq8/CLTools_macOSNMOS_SDK.pkg 1eb5196e069ad6e0abde1d750d967b7ea58f5b97f179dbf07aee2d00ca6c813e
"
RULES=parts/command-line-tools.txt
