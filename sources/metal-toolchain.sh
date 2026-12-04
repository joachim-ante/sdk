# The Metal toolchain, build 27B47 (metal 32023.922): the asset
# com.apple.MobileAsset.MetalToolchain, which Xcode gets with `xcodebuild -downloadComponent
# MetalToolchain`. Its URL and key are what Apple's asset server (gdmf.apple.com) answers with;
# a machine that has the asset has them in
# /System/Library/AssetsV2/com_apple_MobileAsset_MetalToolchain/*.xml. Universal (arm64, x86_64).
NAME=metal-toolchain
VERSION=27B47
KIND=asset
ARCHIVES="
https://updates.cdn-apple.com/MobileAssets2026/mobileassets/022-22478/8A094E5D-0597-4526-BA3F-A3C56614D1E5/com_apple_MobileAsset_MetalToolchain/0FA81854-B432-47C5-9913-0A496FDCAC4B.aar fcea0f3c0b038950bfe1c838ec05af56589b62591c9f9892457bfc1e2b6513d9
"
KEY="zIZ89LUdcdQ66mceeKpURt8POdwcLIu57HoZzQrxsPI="
TAKE=Metal.xctoolchain
RULES=parts/metal-toolchain.txt
