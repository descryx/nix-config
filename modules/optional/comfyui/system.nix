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

  # Pinned Comfy-Org/Z-Image-Turbo revision. Update the revision and all three
  # hashes together; comfy-models verifies each file before ComfyUI uses it.
  modelRevision = "6fc90a3b1b653e935a0d175e260736de25b84df5";
  baseUrl = "https://huggingface.co/Comfy-Org/Z-Image-Turbo/resolve/${modelRevision}/split_files";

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

      echo "Z-Image Turbo INT8 files are ready in $base"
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
