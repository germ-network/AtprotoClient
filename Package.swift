// swift-tools-version: 6.3
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
	name: "AtprotoClient",
	platforms: [.iOS(.v18), .macOS(.v15)],
	products: [
		// Products define the executables and libraries a package produces, making them visible to other packages.
		.library(
			name: "AtprotoClient",
			targets: ["AtprotoClient"],
		),
		.library(name: "AtprotoClientMocks", targets: ["AtprotoClientMocks"]),
		// TXT lookups through the system resolver; compiles to an empty module
		// off Apple platforms.
		.library(name: "AtprotoClientDNSSD", targets: ["AtprotoClientDNSSD"]),
	],
	dependencies: [
		.package(
			url: "https://github.com/germ-network/AtprotoTypes.git",
			// 0.13.0 raises the platform minimums to iOS 18 / macOS 15.
			from: "0.13.0"
		),
		.package(
			url: "https://github.com/germ-network/GermConvenience.git",
			// 0.16.0 adds URL.origin and MockHTTPFetcher.always.
			from: "0.16.0"
		),
		.package(
			url: "https://github.com/apple/swift-crypto.git",
			from: "5.0.0"),
		.package(url: "https://github.com/apple/swift-log", from: "1.6.0"),
		.package(url: "https://github.com/apple/swift-http-types.git", from: "1.5.1"),
	],
	targets: [
		// Targets are the basic building blocks of a package, defining a module or a test suite.
		// Targets can depend on other targets in this package and products from dependencies.
		.target(
			name: "AtprotoClient",
			dependencies: [
				"AtprotoTypes",
				.product(name: "Crypto", package: "swift-crypto"),
				"GermConvenience",
				.product(name: "GermConvenienceHTTP", package: "GermConvenience"),
				.product(name: "HTTPTypes", package: "swift-http-types"),
				.product(name: "Logging", package: "swift-log"),
			]
		),
		.target(
			name: "AtprotoClientMocks",
			dependencies: [
				"AtprotoClient",
				.product(name: "AtprotoTypesMocks", package: "AtprotoTypes"),
				"GermConvenience",
				.product(name: "GermConvenienceHTTP", package: "GermConvenience"),
				.product(name: "GermConvenienceMocks", package: "GermConvenience"),
				.product(name: "HTTPTypes", package: "swift-http-types"),
				.product(name: "Mockable", package: "AtprotoTypes"),
			]
		),
		.target(
			name: "AtprotoClientDNSSD",
			dependencies: ["AtprotoClient", "AtprotoTypes"]
		),
		.testTarget(
			name: "AtprotoClientDNSSDTests",
			dependencies: ["AtprotoClient", "AtprotoClientDNSSD", "AtprotoTypes"]
		),
		.testTarget(
			name: "AtprotoClientTests",
			dependencies: [
				"AtprotoClient", "AtprotoClientMocks",
				.product(name: "GermConvenienceHTTP", package: "GermConvenience"),
				.product(name: "GermConvenienceMocks", package: "GermConvenience"),
				.product(
					name: "GermConvenienceURLSession",
					package: "GermConvenience"),
			]
		),
	]
)
