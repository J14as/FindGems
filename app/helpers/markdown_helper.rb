require "redcarpet"
require "rouge"
require "rouge/plugins/redcarpet"

module MarkdownHelper
  class CodeRenderer < Redcarpet::Render::HTML
    include Rouge::Plugins::Redcarpet

    def block_code(code, language)
      lang = language.to_s.strip.downcase.presence || "ruby"
      lexer = Rouge::Lexer.find_fancy(lang, code) || Rouge::Lexers::PlainText.new
      formatter = Rouge::Formatters::HTML.new
      highlighted = formatter.format(lexer.lex(code))

      <<~HTML
        <div class="code-block group relative my-4 rounded-xl border border-slate-800 bg-slate-950 overflow-hidden shadow-sm" data-controller="clipboard">
          <div class="flex items-center justify-between px-4 py-2 bg-slate-900/90 border-b border-slate-800 text-xs font-mono text-slate-400">
            <span class="uppercase tracking-wider">#{ERB::Util.html_escape(lexer.tag)}</span>
            <button type="button"
                    data-action="clipboard#copy"
                    data-clipboard-text-value="#{ERB::Util.html_escape(code)}"
                    class="inline-flex items-center gap-1.5 px-2 py-1 rounded-md text-slate-300 hover:text-white hover:bg-slate-800 transition cursor-pointer">
              <span data-clipboard-target="label">Copy</span>
            </button>
          </div>
          <pre class="p-4 overflow-x-auto text-sm leading-relaxed font-mono text-slate-100"><code class="highlight language-#{ERB::Util.html_escape(lexer.tag)}">#{highlighted}</code></pre>
        </div>
      HTML
    end
  end

  def render_markdown(text)
    return "".html_safe if text.blank?

    renderer = CodeRenderer.new(
      filter_html: true,
      hard_wrap: false,
      link_attributes: { target: "_blank", rel: "noopener noreferrer" }
    )
    markdown = Redcarpet::Markdown.new(
      renderer,
      fenced_code_blocks: true,
      no_intra_emphasis: true,
      autolink: true,
      tables: true,
      strikethrough: true,
      space_after_headers: true,
      lax_spacing: true
    )

    markdown.render(text.to_s).html_safe
  end
end
