{
  lib,
  stdenvNoCC,
  fetchurl,
  dpkg,
  makeWrapper,
  autoPatchelfHook,
  wrapGAppsHook3,
  alsa-lib,
  at-spi2-atk,
  at-spi2-core,
  atk,
  cairo,
  cups,
  dbus,
  expat,
  gdk-pixbuf,
  glib,
  glibc,
  gtk3,
  libdrm,
  libGL,
  libnotify,
  libsecret,
  libx11,
  libxcb,
  libxcomposite,
  libxdamage,
  libxext,
  libxfixes,
  libxkbcommon,
  libxrandr,
  libxshmfence,
  mesa,
  nspr,
  nss,
  pango,
  patchelf,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "opencode-desktop";
  version = "2.5.1";

  # Prefer the Debian archive over the AppImage: upstream AppImage desktop/icon
  # names changed, while the .deb keeps the Electron install layout stable.
  src = fetchurl {
    url = "https://github.com/anomalyco/opencode/releases/download/v${finalAttrs.version}/opencode-desktop-linux-amd64.deb";
    hash = "sha256-nAt7uNolxiin3sQXedJCsPwzCmV3I44p04LrY2Mk0/I=";
  };

  nativeBuildInputs = [
    dpkg
    makeWrapper
    autoPatchelfHook
    patchelf
    wrapGAppsHook3
  ];

  buildInputs = [
    alsa-lib
    at-spi2-atk
    at-spi2-core
    atk
    cairo
    cups
    dbus
    expat
    gdk-pixbuf
    glib
    gtk3
    libdrm
    libGL
    libnotify
    libsecret
    libx11
    libxcb
    libxcomposite
    libxdamage
    libxext
    libxfixes
    libxkbcommon
    libxrandr
    libxshmfence
    mesa
    nspr
    nss
    pango
  ];

  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;
  dontAutoPatchelf = true;

  unpackPhase = ''
    runHook preUnpack
    dpkg-deb -x $src .
    runHook postUnpack
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p $out/lib/opencode-desktop $out/bin $out/share
    cp -r opt/OpenCode/* $out/lib/opencode-desktop/

    install -Dm644 usr/share/applications/ai.opencode.desktop.desktop \
      $out/share/applications/ai.opencode.desktop.desktop
    substituteInPlace $out/share/applications/ai.opencode.desktop.desktop \
      --replace-fail 'Exec=/opt/OpenCode/ai.opencode %U' "Exec=$out/bin/${finalAttrs.pname} %U"

    for size_dir in usr/share/icons/hicolor/*/apps; do
      size=$(basename "$(dirname "$size_dir")")
      src_icon="$size_dir/ai.opencode.png"
      [ -f "$src_icon" ] && install -Dm644 "$src_icon" \
        "$out/share/icons/hicolor/$size/apps/ai.opencode.png"
    done

    makeWrapper $out/lib/opencode-desktop/ai.opencode $out/bin/${finalAttrs.pname} \
      --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath finalAttrs.buildInputs}"

    cat > $out/bin/opencode-cli << 'EOF'
#!/usr/bin/env bash
# Wrapper for opencode CLI - searches PATH and ~/.opencode/bin
if command -v opencode &>/dev/null; then
  exec opencode "$@"
elif [ -x "$HOME/.opencode/bin/opencode" ]; then
  exec "$HOME/.opencode/bin/opencode" "$@"
else
  echo "Error: opencode CLI not found. Install via: curl -fsSL https://opencode.ai/install | bash" >&2
  exit 1
fi
EOF
    chmod +x $out/bin/opencode-cli

    runHook postInstall
  '';

  postFixup = ''
    autoPatchelf -- $out

    # auto-patchelf's rewrite of the Bun single-file CLI drops its embedded
    # bundle, so restore the original and set only the interpreter.
    install -Dm755 opt/OpenCode/resources/opencode-cli \
      $out/lib/opencode-desktop/resources/opencode-cli
    ${patchelf}/bin/patchelf \
      --set-interpreter ${glibc}/lib/ld-linux-x86-64.so.2 \
      $out/lib/opencode-desktop/resources/opencode-cli
  '';

  meta = {
    description = "OpenCode AI coding agent — Desktop App (Electron)";
    homepage = "https://github.com/anomalyco/opencode";
    license = lib.licenses.asl20;
    platforms = [ "x86_64-linux" ];
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    mainProgram = "opencode-desktop";
  };
})
