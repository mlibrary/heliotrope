# frozen_string_literal: true

module PressHelper
  READER_FONT_STYLESHEET = 'https://fonts.googleapis.com/css?family=Open+Sans:300,400,400i,600,600i,700'

  # Add each press by subdomain, in alphabetical order. List its additional theme
  # stylesheets in load order; use [] if it has none. The configured Typekit ID
  # and parent press stylesheets are loaded separately.
  PRESS_FONT_STYLESHEETS = {
    'a2ru' => [
      'https://fonts.googleapis.com/css?family=Rubik:300,400,400i,500,500i&display=swap'
    ].freeze,
    'aberdeenunipress' => [].freeze,
    'ahpi' => [
      'https://fonts.googleapis.com/css?family=Cardo|Lato:300,400&display=swap'
    ].freeze,
    'amherst' => [].freeze,
    'aperio' => [].freeze,
    'aperiojournals' => [].freeze,
    'asp' => [].freeze,
    'atg' => [
      'https://fonts.googleapis.com/css?family=Open+Sans:400,400i,700,700i|Roboto:400,400i,700,700i&display=swap'
    ].freeze,
    'barpublishing' => [].freeze,
    'belin' => [
      'https://use.typekit.net/rqe4rki.css',
      'https://fonts.googleapis.com/css2?family=Crimson+Text:ital,wght@0,400;0,700;1,400;1,700&family=Muli:ital,wght@0,400;0,700;1,400;1,700&display=swap'
    ].freeze,
    'bigten' => [
      'https://use.typekit.net/leo4nka.css'
    ].freeze,
    'boydellandbrewer' => [
      'https://fonts.googleapis.com/css2?family=Bricolage+Grotesque:opsz,wght@12..96,200..800&family=Caladea:ital,wght@0,400;0,700;1,400;1,700&family=Noto+Sans:ital,wght@0,100..900;1,100..900&display=swap'
    ].freeze,
    'bridwell' => [].freeze,
    'cb' => [].freeze,
    'cjs' => [].freeze,
    'cp' => [].freeze,
    'csas' => [].freeze,
    'cseas' => [].freeze,
    'cv' => [].freeze,
    'demo' => [].freeze,
    'democraticfutures' => [
      'https://fonts.googleapis.com/css2?family=Crimson+Text:ital,wght@0,400;0,700;1,400;1,700&family=Muli:ital,wght@0,400;0,700;1,400;1,700&display=swap'
    ].freeze,
    'dialogue' => [].freeze,
    'ee' => [].freeze,
    'fia' => [
      'https://use.typekit.net/rqe4rki.css',
      'https://fonts.googleapis.com/css2?family=Crimson+Text:ital,wght@0,400;0,700;1,400;1,700&family=Muli:ital,wght@0,400;0,700;1,400;1,700&display=swap'
    ].freeze,
    'gabii' => [
      'https://fonts.googleapis.com/css?family=Cardo|Lato:300,400&display=swap'
    ].freeze,
    'heb' => [
      'https://use.typekit.net/rqe4rki.css'
    ].freeze,
    'heliotrope' => [].freeze,
    'icmc' => [].freeze,
    'indiana' => [
      'https://fonts.iu.edu/style.css?family=BentonSans:regular,bold|GeorgiaPro:regular'
    ].freeze,
    'leverpress' => [].freeze,
    'livedplaces' => [
      'https://fonts.googleapis.com/css2?family=Aleo:ital,wght@0,300..700;1,300..700&family=Montserrat:ital,wght@0,300..700;1,300..700&display=swap'
    ].freeze,
    'lrccs' => [].freeze,
    'maizebooks' => [].freeze,
    'michelt' => [
      'https://use.typekit.net/hfw0vui.css'
    ].freeze,
    'michigan' => [
      'https://use.typekit.net/hfw0vui.css'
    ].freeze,
    'minnesota' => [].freeze,
    'monitoringservicetarget' => [].freeze,
    'mps' => [
      'https://fonts.googleapis.com/css2?family=Crimson+Text:ital,wght@0,400;0,700;1,400;1,700&family=Muli:ital,wght@0,400;0,700;1,400;1,700&display=swap'
    ].freeze,
    'mpubjournals' => [].freeze,
    'msupress' => [].freeze,
    'ncid' => [
      'https://use.typekit.net/rqe4rki.css'
    ].freeze,
    'newprairiepress' => [].freeze,
    'northwestern' => [].freeze,
    'nyupress' => [].freeze,
    'olhjournals' => [].freeze,
    'pennstate' => [].freeze,
    'rekihaku' => [
      'https://fonts.googleapis.com/css?family=Open+Sans:300,400,400i,600,600i,700',
      'https://fonts.googleapis.com/css?family=Roboto+Mono'
    ].freeze,
    'sarpress' => [].freeze,
    'seas' => [
      'https://fonts.googleapis.com/css2?family=Montserrat:ital,wght@0,300;0,400;0,600;1,300;1,400;1,600&display=swap'
    ].freeze,
    'sussex' => [].freeze,
    'um-pccn' => [
      'https://fonts.googleapis.com/css2?family=Roboto:ital,wght@0,400;0,700;1,400;1,700&display=swap'
    ].freeze,
    'ummaa' => [].freeze,
    'uncpress' => [].freeze,
    'vermont' => [
      'https://fonts.googleapis.com/css2?family=Lora:ital,wght@0,400..700;1,400..700&family=Roboto:ital,wght@0,400;0,500;0,700;1,400;1,500;1,700&display=swap'
    ].freeze,
    'westminster' => [
      'https://use.typekit.net/fsc5ebl.css'
    ].freeze
  }.freeze

  mattr_accessor :press_presenter

  def press_presenter
    @press_presenter ||= if defined?(@press.subdomain)
                           PressPresenter.for(@press.subdomain)
                         elsif defined?(@presenter.subdomain)
                           PressPresenter.for(@presenter.subdomain)
                         elsif defined?(@presenter.parent.subdomain)
                           PressPresenter.for(@presenter.parent.subdomain)
                         else
                           # This will be the null object
                           PressPresenter.for(nil)
                         end
  end

  def press_font_stylesheets(reader: false)
    stylesheets = []
    if press_presenter.present?
      typekit_id = press_presenter.typekit
      stylesheets << "https://use.typekit.net/#{typekit_id}.css" if typekit_id.present?

      # Parent fonts precede child fonts; shared URLs keep their last position.
      theme_fonts = press_presenter.press_subdomains.reverse.flat_map do |subdomain|
        PRESS_FONT_STYLESHEETS.fetch(subdomain, [])
      end
      stylesheets.concat(theme_fonts.reverse.uniq.reverse)
    end
    stylesheets << READER_FONT_STYLESHEET if reader
    stylesheets.uniq
  end
end
