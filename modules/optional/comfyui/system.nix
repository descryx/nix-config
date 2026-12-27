{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.comfyui;

  comfy = inputs.comfyui-nix.packages.${pkgs.stdenv.hostPlatform.system}.cuda;

  # Pinned model revisions. Update the revision and matching hashes together;
  # comfy-models verifies each file before ComfyUI uses it.
  modelRevision = "6fc90a3b1b653e935a0d175e260736de25b84df5";
  baseUrl = "https://huggingface.co/Comfy-Org/Z-Image-Turbo/resolve/${modelRevision}/split_files";

  # FLUX.2 klein 4B handles multi-reference image editing; it reuses the
  # Z-Image Qwen3-4B text encoder instead of downloading a second copy.
  fluxRevision = "5b4408e59397a4a37ccb46afe426d8ed86379441";
  fluxVaeRevision = "5b3abca5c0dc1ecd4eaf3340868d09063fc1c965";

  comfyModels = pkgs.writeShellApplication {
    name = "comfy-models";
    runtimeInputs = with pkgs; [
      coreutils
      curl
    ];
    text = ''
      base="$HOME/ComfyUI/models"

      fetch() {
        local url="$1"
        local rel="$2"
        local expected="$3"
        local dest="$base/$rel"
        local part="$dest.part"

        if [[ -f "$dest" ]] \
          && printf '%s  %s\n' "$expected" "$dest" | sha256sum --check --status; then
          echo "ok: $rel"
          return
        fi

        mkdir -p "$(dirname "$dest")"
        echo "downloading: $rel"
        curl --fail --location --retry 3 --retry-delay 5 \
          --continue-at - --output "$part" "$url"

        if ! printf '%s  %s\n' "$expected" "$part" | sha256sum --check; then
          rm -f "$part"
          echo "checksum mismatch for $rel; deleted $part" >&2
          exit 1
        fi

        mv -f "$part" "$dest"
      }

      fetch \
        "${baseUrl}/diffusion_models/z_image_turbo_int8_convrot.safetensors" \
        "diffusion_models/z_image_turbo_int8_convrot.safetensors" \
        "be517ebd47c912a5626a588e1aeea43e6be4a43c0cdcd2b48a2a780d9f358635"

      fetch \
        "${baseUrl}/text_encoders/qwen_3_4b_fp8_mixed.safetensors" \
        "text_encoders/qwen_3_4b_fp8_mixed.safetensors" \
        "72450b19758172c5a7273cf7de729d1c17e7f434a104a00167624cba94f68f15"

      fetch \
        "${baseUrl}/vae/ae.safetensors" \
        "vae/ae.safetensors" \
        "afc8e28272cd15db3919bacdb6918ce9c1ed22e96cb12c4d5ed0fba823529e38"

      fetch \
        "https://huggingface.co/black-forest-labs/FLUX.2-klein-4b-fp8/resolve/${fluxRevision}/flux-2-klein-4b-fp8.safetensors" \
        "diffusion_models/flux-2-klein-4b-fp8.safetensors" \
        "97ed34fe0567e436200f2faee3939b88f2b5d99f8af2a4dc16532c4245c0ccb6"

      fetch \
        "https://huggingface.co/Comfy-Org/Flux-2-Klein-4B/resolve/${fluxVaeRevision}/split_files/vae/flux2-vae.safetensors" \
        "vae/flux2-vae.safetensors" \
        "868fe7b343cc8f3a19dbcfcafbc3d5f888802be3f89bd81b65b3621a066ce8f3"

      echo "Z-Image Turbo and FLUX.2 Klein files are ready in $base"
    '';
  };
in
{
  config = lib.mkIf cfg.enable {
    environment.systemPackages = [
      comfyModels
      (pkgs.writeShellApplication {
        name = "comfy";
        text = ''
          exec ${lib.getExe comfy} --base-directory "$HOME/ComfyUI" --open "$@"
        '';
      })
    ];

    nix.settings = {
      extra-substituters = [ "https://comfyui.cachix.org" ];
      extra-trusted-public-keys = [
        "comfyui.cachix.org-1:33mf9VzoIjzVbp0zwj+fT51HG0y31ZTK3nzYZAX0rec="
      ];
    };
  };
}
