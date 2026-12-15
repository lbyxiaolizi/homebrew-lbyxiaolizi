class Cnb < Formula
  desc "Command-line interface for CNB (cnb.cool) and cloud workspaces"
  homepage "https://github.com/lbyxiaolizi/cnb-cli"
  version "0.1.0"
  license "MIT"

  livecheck do
    url :homepage
    strategy :github_latest
  end

  head do
    url "https://github.com/lbyxiaolizi/cnb-cli.git", branch: "main"
    depends_on "rust" => :build
  end

  on_macos do
    on_arm do
      url "https://github.com/lbyxiaolizi/cnb-cli/releases/download/v#{version}/cnb-v#{version}-aarch64-apple-darwin.tar.gz"
      sha256 "2cbbbaf4154b3193c93cea2463b4a308aef39477602d49310c97ff9d9bec3d63"
    end

    on_intel do
      url "https://github.com/lbyxiaolizi/cnb-cli/releases/download/v#{version}/cnb-v#{version}-x86_64-apple-darwin.tar.gz"
      sha256 "1df25a03bb6f7633662444921b41cf5b7eba5191d5c1961f66e9ae1de2dcb08b"
    end
  end

  on_linux do
    on_arm do
      url "https://github.com/lbyxiaolizi/cnb-cli/releases/download/v#{version}/cnb-v#{version}-aarch64-unknown-linux-musl.tar.gz"
      sha256 "36087f730e7b23117a62341944afedfc142f94218bfd5a88c4e07df6c9ddd2f6"
    end

    on_intel do
      url "https://github.com/lbyxiaolizi/cnb-cli/releases/download/v#{version}/cnb-v#{version}-x86_64-unknown-linux-musl.tar.gz"
      sha256 "572fed7f7b2a2b3096c53ac27c78775706139a7f48612729f46d6a0f7f8d6da1"
    end
  end

  def install
    if build.head?
      system "cargo", "install", *std_cargo_args
      generate_completions_from_executable(bin/"cnb", "completion")
    else
      bin.install "cnb"
      bash_completion.install "completions/cnb.bash" => "cnb"
      zsh_completion.install "completions/_cnb"
      fish_completion.install "completions/cnb.fish"
    end
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/cnb --version")
    assert_match "#compdef cnb", shell_output("#{bin}/cnb completion zsh")

    ENV["CNB_CONFIG_DIR"] = (testpath/"cnb-config").to_s
    system bin/"cnb", "config", "set", "editor", "vim"
    assert_equal "vim\n", shell_output("#{bin}/cnb config get editor")
  end
end
