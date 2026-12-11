# Copyright 1999-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit autotools desktop flag-o-matic toolchain-funcs xdg

DESCRIPTION="Karaoke game inspired by SingStar"
HOMEPAGE="https://usdx.eu/ https://github.com/UltraStar-Deluxe/USDX"
SRC_URI="https://github.com/UltraStar-Deluxe/USDX/archive/refs/tags/v${PV}.tar.gz -> ${P}.tar.gz"
S="${WORKDIR}/USDX-${PV}"

LICENSE="GPL-2+ OFL-1.1"
SLOT="0"
KEYWORDS="~amd64"
IUSE="opencv portaudio projectm"

RDEPEND="
	>=dev-lang/lua-5.1
	<dev-lang/lua-5.6:=
	dev-db/sqlite:3
	media-fonts/dejavu
	media-fonts/freefont
	media-libs/freetype:2
	media-libs/libsdl2[opengl,sound,video]
	media-libs/sdl2-image[jpeg,png]
	>=media-video/ffmpeg-4:=
	<media-video/ffmpeg-10
	virtual/opengl
	x11-libs/libX11
	opencv? (
		>=media-libs/opencv-3:0=[v4l]
		|| (
			>=media-libs/opencv-3:0[ffmpeg]
			>=media-libs/opencv-3:0[gstreamer]
		)
	)
	portaudio? ( media-libs/portaudio )
	projectm? ( media-libs/libprojectm:4= )
"
DEPEND="${RDEPEND}"
BDEPEND="
	>=dev-lang/fpc-3.0.0
	virtual/pkgconfig
	opencv? ( dev-build/cmake )
"

# Free Pascal does not consume GCC's CFLAGS.
QA_FLAGS_IGNORED="usr/bin/ultrastardx"

DOCS=( README.md ChangeLog.txt COPYRIGHT.txt )

src_prepare() {
	default

	# Keep auxiliary files where Gentoo's autotools helpers install them.
	sed -i 's|AC_CONFIG_AUX_DIR(dists/autogen)|AC_CONFIG_AUX_DIR([.])|' \
		configure.ac || die
	# The release archive is not a Git checkout; skip the developer-only check.
	sed -i '/--no-print-directory whitespace-warn/d' Makefile.in || die
	eautoreconf
	cp "${BROOT}/usr/share/automake-${WANT_AUTOMAKE}/install-sh" . || die
}

src_configure() {
	tc-export CC CXX AR RANLIB PKG_CONFIG

	econf \
		--without-portmixer \
		--disable-portmidi \
		--without-porttime \
		--enable-midiemu \
		--disable-debug \
		$(use_with opencv) \
		$(use_with portaudio) \
		$(use_with projectm libprojectM)
}

src_compile() {
	# FPC invokes the linker directly, not through the C compiler driver.
	emake LDFLAGS="$(raw-ldflags)"
}

src_install() {
	# Avoid installing bundled copies of fonts supplied by Gentoo packages.
	emake DESTDIR="${D}" install-exec
	insinto /usr/share/${PN}/plugins
	doins game/plugins/*
	local resource
	insinto /usr/share/${PN}
	for resource in avatars covers languages resources sounds themes; do
		doins -r "game/${resource}"
	done
	use projectm && doins -r game/visuals
	doins LICENSE

	insinto /usr/share/${PN}/fonts
	doins game/fonts/fonts.ini
	insinto /usr/share/${PN}/fonts/NotoSans
	doins game/fonts/NotoSans/*.ttf game/fonts/NotoSans/LICENSE_OFL.txt
	local font
	for font in DejaVuSans DejaVuSans-Bold; do
		dosym -r "/usr/share/fonts/dejavu/${font}.ttf" \
			"/usr/share/${PN}/fonts/DejaVu/${font}.ttf"
	done
	for font in FreeSans FreeSansBold; do
		dosym -r "/usr/share/fonts/freefont/${font}.ttf" \
			"/usr/share/${PN}/fonts/FreeSans/${font}.ttf"
	done

	newicon -s scalable icons/${PN}-icon.svg ${PN}.svg
	domenu dists/${PN}.desktop
	einstalldocs
}
