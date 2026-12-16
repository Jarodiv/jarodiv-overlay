# Copyright 1999-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit cmake xdg

DESCRIPTION="Raspberry Pi Imaging Utility"
HOMEPAGE="https://github.com/raspberrypi/rpi-imager"
SRC_URI="https://github.com/raspberrypi/${PN}/archive/v${PV}.tar.gz -> ${P}.tar.gz"

LICENSE="Apache-2.0"
SLOT="0"
KEYWORDS="~amd64"
IUSE="debug"
RESTRICT="mirror"

BDEPEND="
	>=dev-build/cmake-3.22
	>=dev-libs/protobuf-33.1[protoc,protobuf]
	dev-util/pkgconf
"
DEPEND="
	>=app-arch/libarchive-3.8.6
	>=app-arch/xz-utils-5.8.2
	>=app-arch/zstd-1.5.7
	app-crypt/gpgme
	>=dev-libs/libusb-1.0.29
	dev-libs/nettle
	>=dev-libs/protobuf-33.1:=[protobuf]
	>=dev-qt/qtbase-6.9:6[concurrent,gui,widgets,xml]
	>=dev-qt/qtdeclarative-6.9:6
	>=dev-qt/qtsvg-6.9:6
	net-dns/libidn2
	net-libs/gnutls
	>=net-misc/curl-8.19.0
	sys-fs/udisks:2
	>=sys-libs/liburing-2.2
	virtual/zlib
	virtual/libudev
"
RDEPEND="${DEPEND}
	sys-auth/polkit
"

CMAKE_USE_DIR="${S}/src"

PATCHES=(
	"${FILESDIR}/use-system-dependencies-2.1.0.patch"
)

src_configure() {
	local mycmakeargs=(
		-DCMAKE_BUILD_TYPE=$(usex debug Debug Release)
		-DGENERATE_TIMEZONES_FROM_IANA=OFF
		-DGENERATE_COUNTRIES_FROM_REGDB=OFF
	)

	cmake_src_configure
}
