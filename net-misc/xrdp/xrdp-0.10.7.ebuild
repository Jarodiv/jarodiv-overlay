# Copyright 1999-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit pam systemd

DESCRIPTION="An open source Remote Desktop Protocol server"
HOMEPAGE="http://www.xrdp.org/"
SRC_URI="https://github.com/neutrinolabs/xrdp/releases/download/v${PV}/${P}.tar.gz"

LICENSE="Apache-2.0"
SLOT="0"
KEYWORDS="~amd64 ~x86"
IUSE="aac debug fuse ipv6 kerberos jpeg lame opus pam pixman"
REQUIRED_USE="?? ( kerberos pam )"

RDEPEND="
	dev-libs/openssl:0=
	x11-libs/libX11:0=
	x11-libs/libXfixes:0=
	x11-libs/libXrandr:0=
	aac? ( media-libs/fdk-aac:0= )
	fuse? ( sys-fs/fuse:3= )
	jpeg? ( media-libs/libjpeg-turbo:0= )
	kerberos? ( virtual/krb5:0= )
	lame? ( media-sound/lame:0= )
	opus? ( media-libs/opus:0= )
	pam? ( sys-libs/pam:0= )
	pixman? ( x11-libs/pixman:0= )
	!kerberos? ( !pam? ( virtual/libcrypt:= ) )
"
DEPEND="${RDEPEND}"
BDEPEND="virtual/pkgconfig"

src_prepare() {
	default

	# Disallow root login by default
	sed -i -e '/^AllowRootLogin/s/true/false/' sesman/sesman.ini.in || die
}

src_configure() {
	local myconf=(
		--localstatedir="${EPREFIX}"/var

		$(use_enable pam)
		$(use_enable kerberos)
		--disable-pamuserpass
		--enable-pam-config=arch

		$(use_enable jpeg)
		$(use_enable jpeg tjpeg)
		$(use_enable debug devel-all)
		$(use_enable fuse)
		$(use_enable ipv6)
		$(use_enable aac fdkaac)
		$(use_enable opus)
		$(use_enable lame mp3lame)
		$(use_enable pixman)
		--with-systemdsystemunitdir="$(systemd_get_systemunitdir)"
	)

	econf "${myconf[@]}"
}

src_install() {
	default

	find "${ED}" -name '*.la' -delete || die

	# Upstream generates host-specific keys during installation. Never package them.
	rm -f "${ED}"/etc/xrdp/{rsakeys.ini,cert.pem,key.pem} || die

	# Use our pam.d file since upstream's incompatible with Gentoo
	use pam && newpamd "${FILESDIR}"/xrdp-sesman.pamd xrdp-sesman

	# Also use our startwm.sh
	exeinto /etc/xrdp
	doexe "${FILESDIR}"/startwm.sh

	# Own the key files without including private keys in binary packages.
	: > rsakeys.ini
	: > cert.pem
	: > key.pem
	insinto /etc/xrdp
	insopts -m0600
	doins rsakeys.ini cert.pem key.pem

	newinitd "${FILESDIR}/${PN}-initd" ${PN}
}

pkg_preinst() {
	# Preserve existing RSA keys, or generate them after binary package creation.
	if [[ -f "${EROOT}"/etc/xrdp/rsakeys.ini ]]; then
		cp -- "${EROOT}"/etc/xrdp/rsakeys.ini "${ED}"/etc/xrdp/rsakeys.ini || die
		chmod 0600 "${ED}"/etc/xrdp/rsakeys.ini || die
	else
		einfo "Running xrdp-keygen to generate new rsakeys.ini ..."
		LD_LIBRARY_PATH="${ED}/usr/$(get_libdir)/xrdp" "${ED}"/usr/bin/xrdp-keygen xrdp "${ED}"/etc/xrdp/rsakeys.ini \
			|| die "xrdp-keygen failed to generate RSA keys"
	fi

	# Preserve existing TLS files, including symlinks, across upgrades.
	local file cert="${EROOT}/etc/xrdp/cert.pem" key="${EROOT}/etc/xrdp/key.pem"
	if [[ -e ${cert} || -L ${cert} || -e ${key} || -L ${key} ]]; then
		for file in cert.pem key.pem; do
			rm -f -- "${ED}/etc/xrdp/${file}" || die
			if [[ -e ${EROOT}/etc/xrdp/${file} || -L ${EROOT}/etc/xrdp/${file} ]]; then
				cp -a -- "${EROOT}/etc/xrdp/${file}" "${ED}/etc/xrdp/${file}" || die
			fi
		done
		if [[ ! -e ${cert} || ! -e ${key} ]]; then
			ewarn "Only one of the default xrdp TLS certificate and key exists."
			ewarn "Configure a matching certificate and key before using TLS."
		fi
	else
		einfo "Generating an xrdp TLS certificate and key ..."
		rm -f -- "${ED}"/etc/xrdp/{cert.pem,key.pem} || die
		( umask 077; openssl req -x509 -newkey rsa:2048 -sha256 -nodes \
			-keyout "${ED}/etc/xrdp/key.pem" -out "${ED}/etc/xrdp/cert.pem" \
			-days 365 -subj '/C=US/ST=CA/L=Sunnyvale/O=xrdp/CN=www.xrdp.org' \
			-config /dev/null ) || die "Failed to generate the xrdp TLS certificate and key"
	fi
}

pkg_postinst() {
	# Check for use of bundled rsakeys.ini (installed by default upstream)
	if [[ $(cksum "${EROOT}"/etc/xrdp/rsakeys.ini) == '2935297193 1019 '* ]]
	then
		ewarn "You seem to be using upstream bundled rsakeys.ini. This means that"
		ewarn "your communications are encrypted using a well-known key. Please"
		ewarn "consider regenerating rsakeys.ini using the following command:"
		ewarn
		ewarn "  ${EROOT}/usr/bin/xrdp-keygen xrdp ${EROOT}/etc/xrdp/rsakeys.ini"
		ewarn
	fi

	elog "Various session types require different backend implementations:"
	elog "- sesman-Xvnc requires net-misc/tigervnc[server,xorgmodule]"
	elog "- sesman-Xorgrdp requires net-misc/xorgxrdp"
}
