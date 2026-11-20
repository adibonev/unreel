# The website's own text (privacy, support, a few labels), per language (owner's OK, 2026-11-15).
# Lines the app already has (the hero, How it works, the disclaimer) come from the String Catalog in
# build.py, so the site and the app say the same thing. French gets its narrow spaces in build.py.

EMAIL = "supportunreel@gmail.com"
INSTAGRAM_PRIVACY = "https://privacycenter.instagram.com/policy"
META_PRIVACY = "https://www.facebook.com/privacy/policy/"
APPLE_PRIVACY = "https://www.apple.com/legal/privacy/"
SUBSCRIPTIONS = "https://apps.apple.com/account/subscriptions"

LANGS = ["en", "bg", "de", "es", "fr", "pt-BR"]
NAMES = {"en": "English", "bg": "Български", "de": "Deutsch", "es": "Español", "fr": "Français", "pt-BR": "Português (Brasil)"}

UI = {
    "en": {"download": "Download on the App Store", "alts": ["Unreel: a Reel hidden in the feed", "Unreel: the Feed without Reels", "Unreel: the Unreel tab with the days protected"], "language": "Language"},
    "bg": {"download": "Изтегли от App Store", "alts": ["Unreel: скрит Reel във Feed", "Unreel: Feed без Reels", "Unreel: табът Unreel с дните със защита"], "language": "Език"},
    "de": {"download": "Laden im App Store", "alts": ["Unreel: ein ausgeblendetes Reel im Feed", "Unreel: der Feed ohne Reels", "Unreel: der Unreel-Tab mit den geschützten Tagen"], "language": "Sprache"},
    "es": {"download": "Descárgalo en el App Store", "alts": ["Unreel: un reel oculto en el feed", "Unreel: el feed sin reels", "Unreel: la pestaña Unreel con los días protegidos"], "language": "Idioma"},
    "fr": {"download": "Télécharger dans l’App Store", "alts": ["Unreel : un Reel masqué dans le fil", "Unreel : le fil sans Reels", "Unreel : l’onglet Unreel avec les jours protégés"], "language": "Langue"},
    "pt-BR": {"download": "Baixar na App Store", "alts": ["Unreel: um Reel oculto no feed", "Unreel: o feed sem Reels", "Unreel: a aba Unreel com os dias protegidos"], "language": "Idioma"},
}

# Each section: (heading, [paragraphs], [bullets]). Links: [[text|url]]; the email is linked by build.py.
PRIVACY = {
    "en": {
        "title": "Privacy Policy",
        "updated": "Last updated: 15 November 2026",
        "sections": [
            ("In short", ["Unreel has no account and no server of ours, and your settings and the PIN stay on your iPhone. To see whether our ads on Facebook and Instagram work, Unreel tells Meta when the app is installed or opened and when you start a trial or buy a plan. If your App Store country is in the EU, the UK, Norway, Iceland, Liechtenstein or Switzerland, it asks you first. It never sends Meta anything from Instagram."], []),
            ("Who we are", ["Unreel is an iPhone app that shows Instagram without Reels. It’s made by Adalbert Bonev. You can reach us at EMAIL."], []),
            ("What stays on your iPhone", ["Unreel keeps a few things on your iPhone so it works the way you set it up. They never leave the device, and deleting Unreel deletes them."], [
                "Your settings, such as the Home feed order and whether Stories and Reels sent in DMs are on, and any change waiting its 48 hours.",
                "Your answer to the onboarding question about your time on Instagram, if you gave one.",
                "Your answer to “Help us measure our ads?”, if Unreel asked you.",
                "Your “days protected” streak, the milestones you’ve seen, and how many Reels and suggested posts Unreel hid today.",
                "Your Instagram username, read from Instagram’s page so the Profile tab opens your profile.",
                "Your PIN, if someone set one. Unreel keeps only a salted one-way hash of it in the iPhone’s Keychain, so the PIN itself can’t be read back, not even by us.",
            ]),
            ("Instagram", [
                "Unreel shows Instagram’s own website (instagram.com) inside the app. When you log in, you type your username and password into Instagram’s page and they go straight to Instagram, which is run by Meta. Unreel doesn’t read or keep them. Instagram’s login cookies stay in Unreel’s browser storage on your iPhone, so you stay logged in. What you post, send and see on Instagram is between you and Instagram, under [[Instagram’s Privacy Policy|IGP]]. If you share a photo or video, iOS asks you for access to your camera, microphone or photos, and the file goes to Instagram, not to us.",
                "Unreel only changes what Instagram’s pages show on your screen. It hides Reels and suggested posts and never sends anything to Instagram for you.",
            ], []),
            ("Screen Time", ["With your permission, Unreel uses Apple’s Screen Time to notice when the real Instagram app is used and to lock it after a minute. Apple gives Unreel an anonymous token for the app you pick, never its name or your usage history, and the minutes are counted on your iPhone. None of it is sent anywhere."], []),
            ("Purchases", ["Apple handles the free trial, the subscriptions and the lifetime purchase through the App Store, under [[Apple’s Privacy Policy|APP]]. We never see your payment details. Unreel only asks Apple whether you have an active purchase."], []),
            ("Meta app events", [
                "Unreel uses Meta’s Facebook SDK to measure our ads. It sends Meta only these events: the app was installed or opened, a free trial started, a subscription started, or Lifetime was bought, with the plan, its price and the currency. The SDK adds technical details, such as the iPhone model, the iOS version, the language and an ID it creates for this install of Unreel, and Meta sees your IP address. Unreel doesn’t ask to track you, so it can’t read your iPhone’s advertising identifier, and the SDK’s automatic events are off. Your Instagram username, the pages you open and anything you see, post or send there are never sent to Meta. Meta handles these events under [[Meta’s Privacy Policy|META]].",
                "If your App Store country is in the EU, the UK, Norway, Iceland, Liechtenstein or Switzerland, Unreel asks you once, after setup and before the plans: “Help us measure our ads?” Until you tap Allow, the Facebook SDK isn’t started and nothing is sent to Meta, and after No thanks it stays that way. You can change your answer at any time in the Unreel tab, under Ad measurement. In other countries, Unreel sends these events without asking.",
            ], []),
            ("Internet connections", ["Unreel connects to instagram.com to show Instagram, to the App Store for purchases, to www.apple.com to read the current time, so a 48-hour wait can’t be cut short by changing the iPhone’s clock, and to Meta’s servers for the app events, when they’re on. These servers see your IP address, as with any website. Apart from the app events, Unreel sends them nothing about you."], []),
            ("Notifications", ["Unreel’s own notifications, such as “Instagram is blocked”, are created on your iPhone without a push server. Instagram’s notifications keep coming from the Instagram app."], []),
            ("Children", ["Instagram is for people 13 and older. Unreel is made for Instagram users, so it isn’t meant for children. We don’t keep information about anyone, children included."], []),
            ("Your rights", ["We don’t keep any data about you ourselves, so there’s nothing for us to access, correct or delete. Meta keeps the app events; [[Meta’s Privacy Policy|META]] explains your choices. Deleting Unreel removes everything it kept on your iPhone, including the install ID. If you have a question about this, write to EMAIL."], []),
            ("Changes", ["If this policy changes, we’ll update this page and its date. If Unreel starts sending anything more, this page will say so before that happens."], []),
            ("Contact", ["Questions about privacy: EMAIL."], []),
        ],
    },
    "bg": {
        "title": "Политика за поверителност",
        "updated": "Последна промяна: 15 ноември 2026 г.",
        "sections": [
            ("Накратко", ["Unreel няма профил и няма наш сървър, а настройките ти и ПИН кодът остават на твоя iPhone. За да видим дали рекламите ни във Facebook и Instagram работят, Unreel казва на Meta, когато приложението е инсталирано или отворено и когато започнеш пробен период или купиш план. Ако държавата на твоя App Store е в ЕС, Обединеното кралство, Норвегия, Исландия, Лихтенщайн или Швейцария, първо те пита. Никога не изпраща на Meta нищо от Instagram."], []),
            ("Кои сме", ["Unreel е приложение за iPhone, което показва Instagram без Reels. Създава го Adalbert Bonev. Можеш да ни пишеш на EMAIL."], []),
            ("Какво остава на твоя iPhone", ["Unreel пази няколко неща на твоя iPhone, за да работи така, както го настроиш. Те никога не напускат устройството, а изтриването на Unreel ги изтрива."], [
                "Настройките ти, например подредбата на Feed и дали Stories и Reels, изпратени в съобщения, са включени, както и всяка промяна, която чака своите 48 часа.",
                "Отговорът ти на въпроса при настройката колко време прекарваш в Instagram, ако има такъв.",
                "Отговорът ти на „Ще ни помогнеш ли да измерим рекламите си?“, ако Unreel те е питал.",
                "Поредицата ти „Дни със защита“, кои етапи са ти показани и колко Reels и предложени публикации Unreel е скрил днес.",
                "Потребителското ти име в Instagram, прочетено от страницата на Instagram, за да може разделът Профил да отваря твоя профил.",
                "ПИН кодът ти, ако някой е задал такъв. Unreel пази само еднопосочен хеш на кода (със „сол“) в Keychain на iPhone, така че самият ПИН код не може да се възстанови, дори от нас.",
            ]),
            ("Instagram", [
                "Unreel показва собствения сайт на Instagram (instagram.com) в приложението. Когато влизаш, въвеждаш потребителското си име и паролата в страницата на Instagram и те отиват направо в Instagram, който се управлява от Meta. Unreel не ги чете и не ги пази. Бисквитките за вход на Instagram остават в хранилището на браузъра на Unreel на твоя iPhone, за да не се налага да влизаш всеки път. Това, което публикуваш, изпращаш и виждаш в Instagram, е между теб и Instagram, според [[Политиката за поверителност на Instagram|IGP]]. Ако споделиш снимка или видео, iOS те пита за достъп до камерата, микрофона или снимките, а файлът отива в Instagram, не при нас.",
                "Unreel само променя това, което страниците на Instagram показват на екрана ти. Скрива Reels и предложените публикации и никога не изпраща нищо до Instagram от твое име.",
            ], []),
            ("Екранно време", ["С твое разрешение Unreel използва Екранно време на Apple, за да разбере кога се ползва истинското приложение Instagram и да го заключи след минута. Apple дава на Unreel анонимен идентификатор на избраното приложение, никога името му или историята на ползването ти, а минутите се броят на твоя iPhone. Нищо от това не се изпраща никъде."], []),
            ("Покупки", ["Безплатният пробен период, абонаментите и доживотната покупка минават през Apple и App Store, според [[Политиката за поверителност на Apple|APP]]. Ние никога не виждаме данните ти за плащане. Unreel само пита Apple дали имаш активна покупка."], []),
            ("Събития, изпращани на Meta", [
                "Unreel използва Facebook SDK на Meta, за да измерва рекламите ни. Изпраща на Meta само тези събития: приложението е инсталирано или отворено, започнал е безплатен пробен период, започнал е абонамент или е купен доживотният план, заедно с плана, цената му и валутата. SDK добавя технически данни като модела на iPhone, версията на iOS, езика и идентификатор, който създава за тази инсталация на Unreel, а Meta вижда IP адреса ти. Unreel не те пита дали може да те проследява, така че не може да чете рекламния идентификатор на твоя iPhone, а автоматичните събития на SDK са изключени. Потребителското ти име в Instagram, страниците, които отваряш, и всичко, което виждаш, публикуваш или изпращаш там, никога не се изпращат на Meta. Meta обработва тези събития според [[Политиката за поверителност на Meta|META]].",
                "Ако държавата на твоя App Store е в ЕС, Обединеното кралство, Норвегия, Исландия, Лихтенщайн или Швейцария, Unreel те пита веднъж, след настройката и преди плановете: „Ще ни помогнеш ли да измерим рекламите си?“. Докато не докоснеш „Разреши“, Facebook SDK изобщо не се стартира и нищо не се изпраща на Meta, а след „Не, благодаря“ така и остава. Можеш да промениш отговора си по всяко време в таба Unreel, в „Измерване на рекламите“. В другите държави Unreel изпраща тези събития, без да пита.",
            ], []),
            ("Връзки с интернет", ["Unreel се свързва с instagram.com, за да показва Instagram, с App Store за покупките, с www.apple.com, за да разбере точния час, така че 48-часовото чакане да не може да се съкрати с промяна на часовника на iPhone, и със сървърите на Meta за събитията, когато са включени. Тези сървъри виждат IP адреса ти, както всеки сайт. Освен събитията, Unreel не им изпраща нищо за теб."], []),
            ("Известия", ["Собствените известия на Unreel, като „Instagram е блокиран“, се създават на твоя iPhone, без сървър за push известия. Известията на Instagram продължават да идват от приложението Instagram."], []),
            ("Деца", ["Instagram е за хора на 13 и повече години. Unreel е направен за потребители на Instagram, затова не е предназначен за деца. Не пазим информация за никого, включително за деца."], []),
            ("Твоите права", ["Самите ние не пазим никакви данни за теб, така че няма какво да ти предоставим, коригираме или изтрием. Meta пази събитията, а [[Политиката за поверителност на Meta|META]] обяснява какви са възможностите ти. Изтриването на Unreel премахва всичко, което е пазил на твоя iPhone, включително идентификатора на инсталацията. Ако имаш въпрос за това, пиши на EMAIL."], []),
            ("Промени", ["Ако тази политика се промени, ще обновим тази страница и датата ѝ. Ако Unreel започне да изпраща нещо повече, тази страница ще го каже, преди това да се случи."], []),
            ("Контакт", ["Въпроси за поверителността: EMAIL."], []),
        ],
    },
    "de": {
        "title": "Datenschutzerklärung",
        "updated": "Zuletzt aktualisiert: 15. November 2026",
        "sections": [
            ("Kurz gesagt", ["Unreel hat kein Konto und keinen eigenen Server, und deine Einstellungen und die PIN bleiben auf deinem iPhone. Damit wir sehen, ob unsere Werbung auf Facebook und Instagram funktioniert, sagt Unreel Meta Bescheid, wenn die App installiert oder geöffnet wird und wenn du einen Testzeitraum startest oder einen Plan kaufst. Liegt dein App-Store-Land in der EU, im Vereinigten Königreich, in Norwegen, Island, Liechtenstein oder der Schweiz, fragt Unreel dich vorher. Aus Instagram geht nie etwas an Meta."], []),
            ("Wer wir sind", ["Unreel ist eine iPhone-App, die Instagram ohne Reels zeigt. Sie wird von Adalbert Bonev entwickelt. Du erreichst uns unter EMAIL."], []),
            ("Was auf deinem iPhone bleibt", ["Unreel speichert ein paar Dinge auf deinem iPhone, damit die App so funktioniert, wie du sie eingerichtet hast. Sie verlassen das Gerät nie, und wenn du Unreel löschst, sind sie weg."], [
                "Deine Einstellungen, etwa die Reihenfolge im Home-Feed und ob Stories und Reels in Nachrichten eingeschaltet sind, und jede Änderung, die ihre 48 Stunden wartet.",
                "Deine Antwort auf die Frage beim Einrichten, wie viel Zeit du auf Instagram verbringst, falls du sie beantwortet hast.",
                "Deine Antwort auf „Hilfst du uns, unsere Werbung zu messen?“, falls Unreel dich gefragt hat.",
                "Deine Serie „Geschützte Tage“, die Meilensteine, die du schon gesehen hast, und wie viele Reels und vorgeschlagene Beiträge Unreel heute ausgeblendet hat.",
                "Dein Instagram-Benutzername, den Unreel von der Instagram-Seite liest, damit der Profil-Tab dein Profil öffnet.",
                "Deine PIN, falls jemand eine festgelegt hat. Unreel speichert davon nur einen gesalzenen Einweg-Hash im Schlüsselbund des iPhone, sodass sich die PIN selbst nicht auslesen lässt, auch nicht von uns.",
            ]),
            ("Instagram", [
                "Unreel zeigt die Website von Instagram (instagram.com) in der App. Wenn du dich anmeldest, gibst du Benutzernamen und Passwort auf der Seite von Instagram ein, und sie gehen direkt an Instagram, das von Meta betrieben wird. Unreel liest und speichert sie nicht. Die Anmelde-Cookies von Instagram bleiben im Browserspeicher von Unreel auf deinem iPhone, damit du angemeldet bleibst. Was du auf Instagram postest, sendest und siehst, ist eine Sache zwischen dir und Instagram, gemäß der [[Datenschutzrichtlinie von Instagram|IGP]]. Wenn du ein Foto oder Video teilst, fragt iOS nach Zugriff auf Kamera, Mikrofon oder Fotos, und die Datei geht an Instagram, nicht an uns.",
                "Unreel ändert nur, was die Seiten von Instagram auf deinem Bildschirm zeigen. Es blendet Reels und vorgeschlagene Beiträge aus und sendet nie etwas in deinem Namen an Instagram.",
            ], []),
            ("Bildschirmzeit", ["Mit deiner Erlaubnis nutzt Unreel die Bildschirmzeit von Apple, um zu merken, wann die echte Instagram-App genutzt wird, und sie nach einer Minute zu sperren. Apple gibt Unreel nur ein anonymes Token für die App, die du auswählst, nie ihren Namen oder deinen Nutzungsverlauf, und die Minuten werden auf deinem iPhone gezählt. Nichts davon wird irgendwohin gesendet."], []),
            ("Käufe", ["Den kostenlosen Testzeitraum, die Abos und den lebenslangen Kauf wickelt Apple über den App Store ab, gemäß der [[Datenschutzrichtlinie von Apple|APP]]. Deine Zahlungsdaten sehen wir nie. Unreel fragt Apple nur, ob du einen aktiven Kauf hast."], []),
            ("App-Ereignisse für Meta", [
                "Unreel nutzt das Facebook SDK von Meta, um unsere Werbung zu messen. Es sendet Meta nur diese Ereignisse: Die App wurde installiert oder geöffnet, ein kostenloser Testzeitraum hat begonnen, ein Abo hat begonnen oder der Plan „Lebenslang“ wurde gekauft, jeweils mit dem Plan, seinem Preis und der Währung. Das SDK fügt technische Angaben hinzu, etwa das iPhone-Modell, die iOS-Version, die Sprache und eine ID, die es für diese Installation von Unreel erstellt, und Meta sieht deine IP-Adresse. Unreel fragt nicht, ob es dich tracken darf, kann also die Werbe-ID deines iPhones nicht lesen, und die automatischen Ereignisse des SDK sind aus. Dein Instagram-Benutzername, die Seiten, die du öffnest, und alles, was du dort siehst, postest oder sendest, gehen nie an Meta. Meta verarbeitet diese Ereignisse gemäß der [[Datenschutzrichtlinie von Meta|META]].",
                "Liegt dein App-Store-Land in der EU, im Vereinigten Königreich, in Norwegen, Island, Liechtenstein oder der Schweiz, fragt Unreel dich einmal, nach dem Einrichten und vor den Plänen: „Hilfst du uns, unsere Werbung zu messen?“ Bis du auf „Erlauben“ tippst, wird das Facebook SDK gar nicht gestartet und nichts an Meta gesendet, und nach „Nein, danke“ bleibt es dabei. Du kannst deine Antwort jederzeit im Unreel-Tab unter „Werbung messen“ ändern. In anderen Ländern sendet Unreel diese Ereignisse, ohne zu fragen.",
            ], []),
            ("Internetverbindungen", ["Unreel verbindet sich mit instagram.com, um Instagram anzuzeigen, mit dem App Store für Käufe, mit www.apple.com, um die aktuelle Uhrzeit abzufragen, damit sich eine 48-Stunden-Wartezeit nicht durch Umstellen der iPhone-Uhr verkürzen lässt, und mit den Servern von Meta für die App-Ereignisse, wenn sie eingeschaltet sind. Diese Server sehen deine IP-Adresse, wie bei jeder Website. Außer den App-Ereignissen sendet Unreel ihnen nichts über dich."], []),
            ("Mitteilungen", ["Die eigenen Mitteilungen von Unreel, etwa „Instagram ist gesperrt“, entstehen auf deinem iPhone, ohne Push-Server. Die Mitteilungen von Instagram kommen weiter aus der Instagram-App."], []),
            ("Kinder", ["Instagram ist für Menschen ab 13 Jahren. Unreel ist für Instagram-Nutzer gemacht und deshalb nicht für Kinder gedacht. Wir speichern über niemanden Informationen, auch nicht über Kinder."], []),
            ("Deine Rechte", ["Wir selbst speichern keine Daten über dich, also gibt es nichts, was wir dir herausgeben, berichtigen oder löschen könnten. Meta speichert die App-Ereignisse; welche Möglichkeiten du hast, steht in der [[Datenschutzrichtlinie von Meta|META]]. Wenn du Unreel löschst, ist alles weg, was die App auf deinem iPhone gespeichert hat, auch die Installations-ID. Bei Fragen dazu schreib an EMAIL."], []),
            ("Änderungen", ["Wenn sich diese Erklärung ändert, aktualisieren wir diese Seite und ihr Datum. Falls Unreel jemals mehr senden sollte, steht das hier, bevor es passiert."], []),
            ("Kontakt", ["Fragen zum Datenschutz: EMAIL."], []),
        ],
    },
    "es": {
        "title": "Política de privacidad",
        "updated": "Última actualización: 15 de noviembre de 2026",
        "sections": [
            ("En resumen", ["Unreel no tiene cuenta ni servidor nuestro, y tus ajustes y el PIN se quedan en tu iPhone. Para saber si nuestros anuncios en Facebook e Instagram funcionan, Unreel avisa a Meta cuando se instala o se abre la app y cuando empiezas una prueba o compras un plan. Si el país de tu App Store está en la UE, el Reino Unido, Noruega, Islandia, Liechtenstein o Suiza, primero te lo pregunta. Nunca envía a Meta nada de Instagram."], []),
            ("Quiénes somos", ["Unreel es una app para iPhone que muestra Instagram sin reels. La crea Adalbert Bonev. Puedes escribirnos a EMAIL."], []),
            ("Lo que se queda en tu iPhone", ["Unreel guarda algunas cosas en tu iPhone para funcionar como lo has configurado. Nunca salen del dispositivo y, si borras Unreel, se borran con él."], [
                "Tus ajustes, como el orden del feed de inicio y si las historias y los reels enviados por mensaje están activados, y cualquier cambio que esté esperando sus 48 horas.",
                "Tu respuesta a la pregunta de la configuración sobre tu tiempo en Instagram, si la contestaste.",
                "Tu respuesta a «¿Nos ayudas a medir nuestros anuncios?», si Unreel te lo preguntó.",
                "Tu racha de «Días protegidos», los hitos que ya has visto y cuántos reels y publicaciones sugeridas ha ocultado Unreel hoy.",
                "Tu nombre de usuario de Instagram, que Unreel lee de la página de Instagram para que la pestaña Perfil abra tu perfil.",
                "Tu PIN, si alguien configuró uno. Unreel solo guarda un hash unidireccional con sal en el llavero del iPhone, así que el PIN no se puede recuperar, ni siquiera nosotros.",
            ]),
            ("Instagram", [
                "Unreel muestra la web de Instagram (instagram.com) dentro de la app. Cuando inicias sesión, escribes tu usuario y tu contraseña en la página de Instagram y van directamente a Instagram, que gestiona Meta. Unreel no los lee ni los guarda. Las cookies de inicio de sesión de Instagram se quedan en el almacenamiento del navegador de Unreel en tu iPhone, para que no tengas que volver a iniciar sesión. Lo que publicas, envías y ves en Instagram es cosa tuya y de Instagram, según la [[Política de privacidad de Instagram|IGP]]. Si compartes una foto o un vídeo, iOS te pide acceso a la cámara, el micrófono o las fotos, y el archivo va a Instagram, no a nosotros.",
                "Unreel solo cambia lo que las páginas de Instagram muestran en tu pantalla. Oculta los reels y las publicaciones sugeridas y nunca envía nada a Instagram en tu nombre.",
            ], []),
            ("Tiempo de uso", ["Con tu permiso, Unreel usa Tiempo de uso de Apple para detectar cuándo se usa la app real de Instagram y bloquearla al cabo de un minuto. Apple le da a Unreel un identificador anónimo de la app que eliges, nunca su nombre ni tu historial de uso, y los minutos se cuentan en tu iPhone. Nada de eso se envía a ninguna parte."], []),
            ("Compras", ["Apple gestiona la prueba gratuita, las suscripciones y la compra de por vida a través del App Store, según la [[Política de privacidad de Apple|APP]]. Nunca vemos tus datos de pago. Unreel solo le pregunta a Apple si tienes una compra activa."], []),
            ("Eventos de la app para Meta", [
                "Unreel usa el SDK de Facebook de Meta para medir nuestros anuncios. Solo envía a Meta estos eventos: se instaló o se abrió la app, empezó una prueba gratuita, empezó una suscripción o se compró el plan de por vida, con el plan, su precio y la moneda. El SDK añade datos técnicos, como el modelo de iPhone, la versión de iOS, el idioma y un identificador que crea para esta instalación de Unreel, y Meta ve tu dirección IP. Unreel no te pide permiso para rastrearte, así que no puede leer el identificador de publicidad de tu iPhone, y los eventos automáticos del SDK están desactivados. Tu nombre de usuario de Instagram, las páginas que abres y todo lo que ves, publicas o envías allí nunca se envían a Meta. Meta trata estos eventos según la [[Política de privacidad de Meta|META]].",
                "Si el país de tu App Store está en la UE, el Reino Unido, Noruega, Islandia, Liechtenstein o Suiza, Unreel te lo pregunta una vez, después de la configuración y antes de los planes: «¿Nos ayudas a medir nuestros anuncios?». Hasta que tocas «Permitir», el SDK de Facebook ni siquiera se inicia y no se envía nada a Meta, y después de «No, gracias» todo sigue así. Puedes cambiar tu respuesta cuando quieras en la pestaña Unreel, en «Medición de anuncios». En otros países, Unreel envía estos eventos sin preguntar.",
            ], []),
            ("Conexiones a internet", ["Unreel se conecta a instagram.com para mostrar Instagram, al App Store para las compras, a www.apple.com para saber la hora, de modo que una espera de 48 horas no se pueda acortar cambiando el reloj del iPhone, y a los servidores de Meta para los eventos de la app, cuando están activados. Estos servidores ven tu dirección IP, como cualquier web. Aparte de esos eventos, Unreel no les envía nada sobre ti."], []),
            ("Notificaciones", ["Las notificaciones propias de Unreel, como «Instagram está bloqueado», se crean en tu iPhone, sin servidor de notificaciones push. Las notificaciones de Instagram siguen llegando desde la app de Instagram."], []),
            ("Menores", ["Instagram es para personas de 13 años en adelante. Unreel está hecho para usuarios de Instagram, así que no está pensado para menores. No guardamos información de nadie, tampoco de menores."], []),
            ("Tus derechos", ["Nosotros no guardamos ningún dato sobre ti, así que no hay nada a lo que acceder, que corregir o que borrar. Meta guarda los eventos de la app; la [[Política de privacidad de Meta|META]] explica tus opciones. Al borrar Unreel se elimina todo lo que guardaba en tu iPhone, incluido el identificador de instalación. Si tienes alguna pregunta sobre esto, escribe a EMAIL."], []),
            ("Cambios", ["Si esta política cambia, actualizaremos esta página y su fecha. Si Unreel empezara a enviar algo más, esta página lo diría antes."], []),
            ("Contacto", ["Preguntas sobre privacidad: EMAIL."], []),
        ],
    },
    "fr": {
        "title": "Politique de confidentialité",
        "updated": "Dernière mise à jour : 15 novembre 2026",
        "sections": [
            ("En bref", ["Unreel n’a ni compte ni serveur à nous, et vos réglages et le code PIN restent sur votre iPhone. Pour savoir si nos publicités sur Facebook et Instagram fonctionnent, Unreel prévient Meta quand l’app est installée ou ouverte et quand vous commencez un essai ou achetez une formule. Si le pays de votre App Store est dans l’UE, au Royaume-Uni, en Norvège, en Islande, au Liechtenstein ou en Suisse, Unreel vous le demande d’abord. Il n’envoie jamais rien d’Instagram à Meta."], []),
            ("Qui sommes-nous ?", ["Unreel est une app iPhone qui affiche Instagram sans Reels. Elle est créée par Adalbert Bonev. Vous pouvez nous écrire à EMAIL."], []),
            ("Ce qui reste sur votre iPhone", ["Unreel garde quelques informations sur votre iPhone pour fonctionner comme vous l’avez configuré. Elles ne quittent jamais l’appareil, et supprimer Unreel les supprime."], [
                "Vos réglages, comme l’ordre du fil d’accueil et l’activation des stories et des Reels envoyés en message, ainsi que tout changement qui attend ses 48 heures.",
                "Votre réponse à la question de la configuration sur votre temps passé sur Instagram, si vous y avez répondu.",
                "Votre réponse à « Vous nous aidez à mesurer nos publicités ? », si Unreel vous l’a demandé.",
                "Votre série « Jours protégés », les étapes déjà affichées et le nombre de Reels et de publications suggérées masqués aujourd’hui.",
                "Votre nom d’utilisateur Instagram, lu sur la page d’Instagram pour que l’onglet Profil ouvre votre profil.",
                "Votre code PIN, si quelqu’un en a défini un. Unreel n’en garde qu’une empreinte salée et irréversible dans le trousseau de l’iPhone, si bien que le code lui-même ne peut pas être retrouvé, même par nous.",
            ]),
            ("Instagram", [
                "Unreel affiche le site web d’Instagram (instagram.com) dans l’app. Quand vous vous connectez, vous saisissez votre nom d’utilisateur et votre mot de passe sur la page d’Instagram, et ils vont directement à Instagram, qui est exploité par Meta. Unreel ne les lit pas et ne les garde pas. Les cookies de connexion d’Instagram restent dans le stockage du navigateur d’Unreel sur votre iPhone, pour que vous restiez connecté. Ce que vous publiez, envoyez et voyez sur Instagram ne concerne que vous et Instagram, selon la [[Politique de confidentialité d’Instagram|IGP]]. Si vous partagez une photo ou une vidéo, iOS vous demande l’accès à l’appareil photo, au micro ou aux photos, et le fichier va à Instagram, pas à nous.",
                "Unreel change seulement ce que les pages d’Instagram affichent sur votre écran. L’app masque les Reels et les publications suggérées et n’envoie jamais rien à Instagram en votre nom.",
            ], []),
            ("Temps d’écran", ["Avec votre autorisation, Unreel utilise Temps d’écran d’Apple pour savoir quand la vraie app Instagram est utilisée et la verrouiller au bout d’une minute. Apple fournit à Unreel un jeton anonyme pour l’app choisie, jamais son nom ni votre historique d’utilisation, et les minutes sont comptées sur votre iPhone. Rien de tout cela n’est envoyé nulle part."], []),
            ("Achats", ["Apple gère l’essai gratuit, les abonnements et l’achat à vie via l’App Store, selon la [[Politique de confidentialité d’Apple|APP]]. Nous ne voyons jamais vos informations de paiement. Unreel demande seulement à Apple si vous avez un achat actif."], []),
            ("Événements d’app pour Meta", [
                "Unreel utilise le SDK Facebook de Meta pour mesurer nos publicités. Il n’envoie à Meta que ces événements : l’app a été installée ou ouverte, un essai gratuit a commencé, un abonnement a commencé ou la formule À vie a été achetée, avec la formule, son prix et la devise. Le SDK ajoute des informations techniques, comme le modèle d’iPhone, la version d’iOS, la langue et un identifiant qu’il crée pour cette installation d’Unreel, et Meta voit votre adresse IP. Unreel ne demande pas à vous suivre, il ne peut donc pas lire l’identifiant publicitaire de votre iPhone, et les événements automatiques du SDK sont désactivés. Votre nom d’utilisateur Instagram, les pages que vous ouvrez et tout ce que vous y voyez, publiez ou envoyez ne sont jamais envoyés à Meta. Meta traite ces événements selon la [[Politique de confidentialité de Meta|META]].",
                "Si le pays de votre App Store est dans l’UE, au Royaume-Uni, en Norvège, en Islande, au Liechtenstein ou en Suisse, Unreel vous pose la question une fois, après la configuration et avant les formules : « Vous nous aidez à mesurer nos publicités ? » Tant que vous n’avez pas touché « Autoriser », le SDK Facebook n’est même pas lancé et rien n’est envoyé à Meta, et après « Non merci », rien ne change. Vous pouvez changer votre réponse à tout moment dans l’onglet Unreel, sous « Mesure des publicités ». Dans les autres pays, Unreel envoie ces événements sans demander.",
            ], []),
            ("Connexions à Internet", ["Unreel se connecte à instagram.com pour afficher Instagram, à l’App Store pour les achats, à www.apple.com pour connaître l’heure exacte, afin qu’une attente de 48 heures ne puisse pas être raccourcie en changeant l’horloge de l’iPhone, et aux serveurs de Meta pour les événements d’app, quand ils sont activés. Ces serveurs voient votre adresse IP, comme n’importe quel site. En dehors de ces événements, Unreel ne leur envoie rien sur vous."], []),
            ("Notifications", ["Les notifications d’Unreel, comme « Instagram est bloqué », sont créées sur votre iPhone, sans serveur de notifications push. Les notifications d’Instagram continuent d’arriver depuis l’app Instagram."], []),
            ("Enfants", ["Instagram est réservé aux personnes de 13 ans et plus. Unreel est conçu pour les utilisateurs d’Instagram, il n’est donc pas destiné aux enfants. Nous ne conservons d’informations sur personne, enfants compris."], []),
            ("Vos droits", ["Nous ne conservons nous-mêmes aucune donnée vous concernant, il n’y a donc rien à consulter, corriger ou supprimer de notre côté. Meta conserve les événements d’app ; la [[Politique de confidentialité de Meta|META]] explique vos choix. Supprimer Unreel efface tout ce que l’app gardait sur votre iPhone, y compris l’identifiant d’installation. Pour toute question à ce sujet, écrivez à EMAIL."], []),
            ("Modifications", ["Si cette politique change, nous mettrons à jour cette page et sa date. Si Unreel venait à envoyer autre chose, cette page le dirait avant."], []),
            ("Contact", ["Questions sur la confidentialité : EMAIL."], []),
        ],
    },
    "pt-BR": {
        "title": "Política de Privacidade",
        "updated": "Última atualização: 15 de novembro de 2026",
        "sections": [
            ("Resumindo", ["O Unreel não tem conta nem servidor nosso, e seus ajustes e o PIN ficam no seu iPhone. Para saber se nossos anúncios no Facebook e no Instagram funcionam, o Unreel avisa a Meta quando o app é instalado ou aberto e quando você começa um teste ou compra um plano. Se o país da sua App Store for da UE, o Reino Unido, a Noruega, a Islândia, o Liechtenstein ou a Suíça, ele pergunta antes. Ele nunca envia nada do Instagram para a Meta."], []),
            ("Quem somos", ["O Unreel é um app para iPhone que mostra o Instagram sem Reels. Ele é feito por Adalbert Bonev. Você pode falar com a gente em EMAIL."], []),
            ("O que fica no seu iPhone", ["O Unreel guarda algumas coisas no seu iPhone para funcionar do jeito que você configurou. Elas nunca saem do aparelho, e apagar o Unreel apaga tudo isso."], [
                "Seus ajustes, como a ordem do feed da página inicial e se os stories e os Reels enviados por mensagem estão ativados, além de qualquer mudança que esteja esperando as 48 horas.",
                "Sua resposta à pergunta da configuração sobre o seu tempo no Instagram, se você respondeu.",
                "Sua resposta a “Quer nos ajudar a medir nossos anúncios?”, se o Unreel perguntou.",
                "Sua sequência de “Dias protegidos”, os marcos que você já viu e quantos Reels e posts sugeridos o Unreel ocultou hoje.",
                "Seu nome de usuário do Instagram, lido da página do Instagram para que a aba Perfil abra o seu perfil.",
                "Seu PIN, se alguém definiu um. O Unreel guarda só um hash irreversível com salt no Keychain do iPhone, então o PIN em si não pode ser recuperado, nem por nós.",
            ]),
            ("Instagram", [
                "O Unreel mostra o site do Instagram (instagram.com) dentro do app. Quando você entra, digita seu nome de usuário e sua senha na página do Instagram, e eles vão direto para o Instagram, que é administrado pela Meta. O Unreel não lê nem guarda esses dados. Os cookies de login do Instagram ficam no armazenamento do navegador do Unreel no seu iPhone, para você continuar conectado. O que você posta, envia e vê no Instagram é entre você e o Instagram, de acordo com a [[Política de Privacidade do Instagram|IGP]]. Se você compartilhar uma foto ou um vídeo, o iOS pede acesso à câmera, ao microfone ou às fotos, e o arquivo vai para o Instagram, não para nós.",
                "O Unreel só muda o que as páginas do Instagram mostram na sua tela. Ele oculta os Reels e os posts sugeridos e nunca envia nada ao Instagram em seu nome.",
            ], []),
            ("Tempo de Uso", ["Com a sua permissão, o Unreel usa o Tempo de Uso da Apple para perceber quando o app de verdade do Instagram é usado e bloqueá-lo depois de um minuto. A Apple dá ao Unreel um token anônimo do app que você escolhe, nunca o nome dele nem o seu histórico de uso, e os minutos são contados no seu iPhone. Nada disso é enviado para lugar nenhum."], []),
            ("Compras", ["A Apple cuida do teste grátis, das assinaturas e da compra vitalícia pela App Store, de acordo com a [[Política de Privacidade da Apple|APP]]. Nunca vemos seus dados de pagamento. O Unreel só pergunta à Apple se você tem uma compra ativa."], []),
            ("Eventos do app para a Meta", [
                "O Unreel usa o SDK do Facebook, da Meta, para medir nossos anúncios. Ele envia para a Meta só estes eventos: o app foi instalado ou aberto, um teste grátis começou, uma assinatura começou ou o plano Vitalício foi comprado, com o plano, o preço e a moeda. O SDK acrescenta dados técnicos, como o modelo do iPhone, a versão do iOS, o idioma e um ID que ele cria para esta instalação do Unreel, e a Meta vê seu endereço IP. O Unreel não pede para rastrear você, então não consegue ler o identificador de publicidade do seu iPhone, e os eventos automáticos do SDK estão desligados. Seu nome de usuário do Instagram, as páginas que você abre e tudo o que você vê, publica ou envia por lá nunca são enviados para a Meta. A Meta trata esses eventos de acordo com a [[Política de Privacidade da Meta|META]].",
                "Se o país da sua App Store for da UE, o Reino Unido, a Noruega, a Islândia, o Liechtenstein ou a Suíça, o Unreel pergunta uma vez, depois da configuração e antes dos planos: “Quer nos ajudar a medir nossos anúncios?”. Até você tocar em “Permitir”, o SDK do Facebook nem é iniciado e nada é enviado para a Meta, e depois de “Não, obrigado” continua assim. Você pode mudar sua resposta quando quiser na aba Unreel, em “Medição de anúncios”. Nos outros países, o Unreel envia esses eventos sem perguntar.",
            ], []),
            ("Conexões com a internet", ["O Unreel se conecta ao instagram.com para mostrar o Instagram, à App Store para as compras, ao www.apple.com para saber a hora certa, para que uma espera de 48 horas não possa ser encurtada mudando o relógio do iPhone, e aos servidores da Meta para os eventos do app, quando estão ativados. Esses servidores veem seu endereço IP, como qualquer site. Fora esses eventos, o Unreel não envia nada sobre você para eles."], []),
            ("Notificações", ["As notificações do próprio Unreel, como “O Instagram está bloqueado”, são criadas no seu iPhone, sem servidor de notificações push. As notificações do Instagram continuam vindo do app do Instagram."], []),
            ("Crianças", ["O Instagram é para pessoas a partir de 13 anos. O Unreel é feito para quem usa o Instagram, então não é pensado para crianças. Não guardamos informações de ninguém, nem de crianças."], []),
            ("Seus direitos", ["Nós mesmos não guardamos nenhum dado sobre você, então não há nada para acessarmos, corrigirmos ou apagarmos. A Meta guarda os eventos do app; a [[Política de Privacidade da Meta|META]] explica suas opções. Apagar o Unreel remove tudo o que ele guardava no seu iPhone, inclusive o ID da instalação. Se tiver alguma dúvida sobre isso, escreva para EMAIL."], []),
            ("Mudanças", ["Se esta política mudar, vamos atualizar esta página e a data dela. Se o Unreel começar a enviar mais alguma coisa, esta página vai dizer isso antes."], []),
            ("Contato", ["Dúvidas sobre privacidade: EMAIL."], []),
        ],
    },
}

SUPPORT = {
    "en": {
        "title": "Support",
        "reply": "Write to us and we’ll get back to you as soon as we can.",
        "sections": [
            ("How do I stop protection?", ["Open the Unreel tab and tap Stop protection. With the PIN it stops right away. Without it, it stops 48 hours later, and you can cancel until then. Once it has stopped, delete the Unreel automation in Shortcuts to open the real Instagram as before. Unreel itself keeps hiding Reels."]),
            ("I forgot the PIN", ["The PIN belongs to the person who picked it, and Unreel keeps only a hash of it, so nobody can look it up, us included. Tap “I don’t have the PIN” and the change you asked for happens after 48 hours. Removing a PIN you don’t know works the same way: after 48 hours it’s gone and you can set a new one. After 5 wrong tries the keypad locks for an hour."]),
            ("How do I remove the Shortcuts automation?", ["Open the Shortcuts app, tap Automation, swipe left on the automation that opens Unreel, and tap Delete. While protection is on, Screen Time still locks the real Instagram app after a minute."]),
            ("Opening Instagram doesn’t always bring me to Unreel", ["The redirect is a Shortcuts automation. In Shortcuts, check that the Instagram automation is set to Run Immediately and that its action is Open Unreel, from Unreel. In the Unreel tab, the Automation row shows whether it works and offers Test again when it doesn’t. If an automation doesn’t run, Screen Time still locks the real Instagram after a minute and sends you to Unreel."]),
            ("The real Instagram app is locked", ["Screen Time locks it after about a minute of use and sends you to Unreel, where Instagram works without Reels. Instagram’s notifications pause while it’s locked, and the lock lifts when the automation runs again."]),
            ("Restore purchases", ["On a new iPhone, or after reinstalling Unreel, tap Restore Purchases on Unreel’s plans screen. Use the same Apple Account you bought with."]),
            ("Cancel or change a subscription", ["Apple manages subscriptions. On your iPhone, go to Settings, tap your name, then Subscriptions, or open [[apps.apple.com/account/subscriptions|SUBS]]. Cancel at least 24 hours before the current period ends to avoid the next charge. Deleting Unreel doesn’t cancel a subscription."]),
            ("What Unreel can’t do", ["Unreel shows Instagram’s website, so calls, Live, Repost and music on posts aren’t there, because they’re only in the Instagram app. On iOS 26 or later, Post in Instagram in the Unreel tab opens the real Instagram app for 15 minutes, up to twice a day, for things like music or Close Friends."]),
            ("Uninstalling", ["Delete Unreel like any other app. Your settings, streak and PIN go with it. Also delete the automation in Shortcuts so that tapping Instagram opens Instagram again. A subscription keeps running until you cancel it in Settings."]),
        ],
    },
    "bg": {
        "title": "Поддръжка",
        "reply": "Пиши ни и ще ти отговорим възможно най-скоро.",
        "sections": [
            ("Как да спра защитата?", ["Отвори таба Unreel и докосни „Спиране на защитата“. С ПИН кода тя спира веднага. Без него спира след 48 часа и дотогава можеш да се откажеш. Когато спре, изтрий автоматизацията на Unreel в Бързи команди, за да отваряш истинския Instagram както преди. Самият Unreel продължава да скрива Reels."]),
            ("Забравих ПИН кода", ["ПИН кодът е на човека, който го е избрал, а Unreel пази само хеш от него, затова никой не може да го види, включително ние. Докосни „Нямам ПИН кода“ и промяната, която искаш, ще стане след 48 часа. Премахването на ПИН код, който не знаеш, става по същия начин: след 48 часа той изчезва и можеш да зададеш нов. След 5 грешни опита клавиатурата се заключва за един час."]),
            ("Как да премахна автоматизацията в Бързи команди?", ["Отвори Бързи команди, докосни „Автоматизация“, плъзни наляво върху автоматизацията, която отваря Unreel, и докосни „Изтрий“. Докато защитата е включена, Екранно време пак заключва истинския Instagram след минута."]),
            ("Instagram не винаги ме прехвърля в Unreel", ["Пренасочването е автоматизация в Бързи команди. Там провери дали автоматизацията за Instagram е с „Изпълнение веднага“ и дали действието ѝ е „Отваряне на Unreel“ от Unreel. В таба Unreel редът „Автоматизация“ показва дали работи и предлага „Тествай отново“, когато не работи. Ако автоматизация не се стартира, Екранно време пак заключва истинския Instagram след минута и те праща в Unreel."]),
            ("Истинското приложение Instagram е заключено", ["Екранно време го заключва след около минута ползване и те праща в Unreel, където Instagram работи без Reels. Докато е заключено, известията на Instagram са спрени, а заключването изчезва, когато автоматизацията се стартира отново."]),
            ("Възстановяване на покупки", ["На нов iPhone или след преинсталиране на Unreel докосни „Възстанови покупките“ в екрана с плановете. Използвай същия Apple акаунт, с който е направена покупката."]),
            ("Отказ или смяна на абонамент", ["Абонаментите се управляват от Apple. На iPhone отвори Настройки, докосни името си, после Абонаменти, или отвори [[apps.apple.com/account/subscriptions|SUBS]]. Откажи поне 24 часа преди края на текущия период, за да няма ново таксуване. Изтриването на Unreel не отказва абонамента."]),
            ("Какво Unreel не може", ["Unreel показва сайта на Instagram, затова обажданията, Live, Repost и музиката към публикации ги няма, защото са само в приложението Instagram. На iOS 26 и по-нови „Публикувай в Instagram“ в таба Unreel отваря истинското приложение Instagram за 15 минути, до два пъти на ден, за неща като музика или Close Friends."]),
            ("Изтриване на приложението", ["Изтрий Unreel като всяко друго приложение. Настройките, поредицата и ПИН кодът се изтриват с него. Изтрий и автоматизацията в Бързи команди, за да може докосването на Instagram пак да отваря Instagram. Абонаментът продължава, докато не го откажеш в Настройки."]),
        ],
    },
    "de": {
        "title": "Hilfe",
        "reply": "Schreib uns, und wir melden uns so schnell wie möglich.",
        "sections": [
            ("Wie beende ich den Schutz?", ["Öffne den Unreel-Tab und tippe auf „Schutz beenden“. Mit der PIN endet er sofort. Ohne PIN endet er 48 Stunden später, und bis dahin kannst du es abbrechen. Wenn der Schutz beendet ist, lösche die Unreel-Automation in Kurzbefehle, um die echte Instagram-App wieder wie früher zu öffnen. Unreel selbst blendet Reels weiter aus."]),
            ("Ich habe die PIN vergessen", ["Die PIN gehört der Person, die sie gewählt hat, und Unreel speichert nur einen Hash davon. Niemand kann sie nachschlagen, auch wir nicht. Tippe auf „Ich habe die PIN nicht“, dann passiert die gewünschte Änderung nach 48 Stunden. Eine PIN, die du nicht kennst, entfernst du genauso: Nach 48 Stunden ist sie weg, und du kannst eine neue festlegen. Nach 5 falschen Versuchen ist das Tastenfeld eine Stunde gesperrt."]),
            ("Wie entferne ich die Kurzbefehle-Automation?", ["Öffne die App Kurzbefehle, tippe auf „Automation“, wische auf der Automation, die Unreel öffnet, nach links und tippe auf „Löschen“. Solange der Schutz aktiv ist, sperrt Bildschirmzeit die echte Instagram-App weiterhin nach einer Minute."]),
            ("Instagram bringt mich nicht immer zu Unreel", ["Die Weiterleitung ist eine Automation in Kurzbefehle. Prüfe dort, ob die Instagram-Automation auf „Sofort ausführen“ steht und ihre Aktion „Unreel öffnen“ von Unreel ist. Im Unreel-Tab zeigt die Zeile „Automation“, ob sie funktioniert, und bietet „Erneut testen“ an, wenn nicht. Läuft eine Automation nicht, sperrt Bildschirmzeit die echte Instagram-App trotzdem nach einer Minute und schickt dich zu Unreel."]),
            ("Die echte Instagram-App ist gesperrt", ["Bildschirmzeit sperrt sie nach etwa einer Minute Nutzung und schickt dich zu Unreel, wo Instagram ohne Reels läuft. Solange sie gesperrt ist, sind die Mitteilungen von Instagram pausiert, und die Sperre endet, sobald die Automation wieder läuft."]),
            ("Käufe wiederherstellen", ["Tippe auf einem neuen iPhone oder nach dem Neuinstallieren von Unreel im Bildschirm mit den Plänen auf „Käufe wiederherstellen“. Nutze denselben Apple Account wie beim Kauf."]),
            ("Abo kündigen oder ändern", ["Abos verwaltet Apple. Öffne auf deinem iPhone die Einstellungen, tippe auf deinen Namen und dann auf „Abonnements“, oder öffne [[apps.apple.com/account/subscriptions|SUBS]]. Kündige mindestens 24 Stunden vor Ende des laufenden Zeitraums, damit nichts mehr abgebucht wird. Wenn du Unreel löschst, ist ein Abo nicht gekündigt."]),
            ("Was Unreel nicht kann", ["Unreel zeigt die Instagram-Website, deshalb fehlen Anrufe, Live, Repost und Musik in Beiträgen, die es nur in der Instagram-App gibt. Ab iOS 26 öffnet „In Instagram posten“ im Unreel-Tab die echte Instagram-App für 15 Minuten, bis zu zweimal am Tag, etwa für Musik oder Enge Freunde."]),
            ("Deinstallieren", ["Lösche Unreel wie jede andere App. Deine Einstellungen, deine Serie und die PIN werden mit gelöscht. Lösche auch die Automation in Kurzbefehle, damit ein Tippen auf Instagram wieder Instagram öffnet. Ein Abo läuft weiter, bis du es in den Einstellungen kündigst."]),
        ],
    },
    "es": {
        "title": "Ayuda",
        "reply": "Escríbenos y te responderemos lo antes posible.",
        "sections": [
            ("¿Cómo detengo la protección?", ["Abre la pestaña Unreel y toca «Detener la protección». Con el PIN, se detiene al instante. Sin él, se detiene 48 horas después y puedes cancelarlo hasta entonces. Cuando se haya detenido, elimina la automatización de Unreel en Atajos para volver a abrir el Instagram real como antes. Unreel sigue ocultando los reels."]),
            ("He olvidado el PIN", ["El PIN es de la persona que lo eligió, y Unreel solo guarda un hash, así que nadie puede consultarlo, ni siquiera nosotros. Toca «No tengo el PIN» y el cambio que pediste se aplicará en 48 horas. Quitar un PIN que no conoces funciona igual: a las 48 horas desaparece y puedes configurar uno nuevo. Tras 5 intentos incorrectos, el teclado se bloquea durante una hora."]),
            ("¿Cómo elimino la automatización de Atajos?", ["Abre la app Atajos, toca «Automatización», desliza hacia la izquierda sobre la automatización que abre Unreel y toca «Eliminar». Mientras la protección esté activada, Tiempo de uso seguirá bloqueando el Instagram real al cabo de un minuto."]),
            ("Abrir Instagram no siempre me lleva a Unreel", ["La redirección es una automatización de Atajos. En Atajos, comprueba que la automatización de Instagram esté en «Ejecutar inmediatamente» y que su acción sea «Abrir Unreel», de Unreel. En la pestaña Unreel, la fila «Automatización» indica si funciona y ofrece «Probar de nuevo» cuando no. Si una automatización no se ejecuta, Tiempo de uso igualmente bloquea el Instagram real al cabo de un minuto y te manda a Unreel."]),
            ("La app real de Instagram está bloqueada", ["Tiempo de uso la bloquea tras un minuto de uso, más o menos, y te manda a Unreel, donde Instagram funciona sin reels. Mientras está bloqueada, las notificaciones de Instagram se pausan, y el bloqueo se quita cuando la automatización vuelve a ejecutarse."]),
            ("Restaurar compras", ["En un iPhone nuevo, o después de reinstalar Unreel, toca «Restaurar compras» en la pantalla de planes. Usa la misma cuenta de Apple con la que compraste."]),
            ("Cancelar o cambiar una suscripción", ["Apple gestiona las suscripciones. En tu iPhone, ve a Ajustes, toca tu nombre y luego Suscripciones, o abre [[apps.apple.com/account/subscriptions|SUBS]]. Cancela al menos 24 horas antes de que termine el periodo actual para que no se te vuelva a cobrar. Borrar Unreel no cancela la suscripción."]),
            ("Lo que Unreel no puede hacer", ["Unreel muestra la web de Instagram, así que no tiene llamadas, Live, Repost ni música en las publicaciones, porque solo están en la app de Instagram. En iOS 26 o posterior, «Publicar en Instagram» en la pestaña Unreel abre la app real de Instagram durante 15 minutos, hasta dos veces al día, para cosas como la música o Mejores amigos."]),
            ("Desinstalar", ["Borra Unreel como cualquier otra app. Tus ajustes, tu racha y tu PIN se borran con ella. Elimina también la automatización en Atajos para que, al tocar Instagram, se vuelva a abrir Instagram. La suscripción sigue activa hasta que la canceles en Ajustes."]),
        ],
    },
    "fr": {
        "title": "Assistance",
        "reply": "Écrivez-nous et nous vous répondrons dès que possible.",
        "sections": [
            ("Comment arrêter la protection ?", ["Ouvrez l’onglet Unreel et touchez « Arrêter la protection ». Avec le code PIN, elle s’arrête immédiatement. Sans lui, elle s’arrête 48 heures plus tard, et vous pouvez annuler d’ici là. Une fois la protection arrêtée, supprimez l’automatisation Unreel dans Raccourcis pour ouvrir le vrai Instagram comme avant. Unreel continue de masquer les Reels."]),
            ("J’ai oublié le code PIN", ["Le code PIN appartient à la personne qui l’a choisi, et Unreel n’en garde qu’une empreinte : personne ne peut le retrouver, nous non plus. Touchez « Je n’ai pas le code PIN » et le changement demandé se fera après 48 heures. Supprimer un code PIN que vous ne connaissez pas fonctionne de la même façon : au bout de 48 heures, il disparaît et vous pouvez en définir un nouveau. Après 5 essais erronés, le clavier se verrouille pendant une heure."]),
            ("Comment supprimer l’automatisation Raccourcis ?", ["Ouvrez l’app Raccourcis, touchez « Automatisation », balayez vers la gauche l’automatisation qui ouvre Unreel et touchez « Supprimer ». Tant que la protection est active, Temps d’écran verrouille toujours le vrai Instagram au bout d’une minute."]),
            ("Ouvrir Instagram ne m’amène pas toujours dans Unreel", ["La redirection est une automatisation Raccourcis. Dans Raccourcis, vérifiez que l’automatisation pour Instagram est réglée sur « Exécuter immédiatement » et que son action est « Ouvrir Unreel », d’Unreel. Dans l’onglet Unreel, la ligne « Automatisation » indique si elle fonctionne et propose « Tester à nouveau » quand ce n’est pas le cas. Si une automatisation ne s’exécute pas, Temps d’écran verrouille quand même le vrai Instagram au bout d’une minute et vous renvoie vers Unreel."]),
            ("La vraie app Instagram est verrouillée", ["Temps d’écran la verrouille après environ une minute d’utilisation et vous renvoie vers Unreel, où Instagram fonctionne sans Reels. Tant qu’elle est verrouillée, les notifications d’Instagram sont en pause, et le verrouillage est levé dès que l’automatisation s’exécute à nouveau."]),
            ("Restaurer les achats", ["Sur un nouvel iPhone, ou après avoir réinstallé Unreel, touchez « Restaurer les achats » sur l’écran des formules. Utilisez le même compte Apple que pour l’achat."]),
            ("Résilier ou changer un abonnement", ["Apple gère les abonnements. Sur votre iPhone, ouvrez Réglages, touchez votre nom, puis Abonnements, ou ouvrez [[apps.apple.com/account/subscriptions|SUBS]]. Résiliez au moins 24 heures avant la fin de la période en cours pour ne pas être facturé à nouveau. Supprimer Unreel ne résilie pas l’abonnement."]),
            ("Ce qu’Unreel ne fait pas", ["Unreel affiche le site web d’Instagram : les appels, le Live, Repost et la musique sur les publications n’y sont pas, car ils n’existent que dans l’app Instagram. Avec iOS 26 ou version ultérieure, « Publier dans Instagram » dans l’onglet Unreel ouvre la vraie app Instagram pendant 15 minutes, jusqu’à deux fois par jour, par exemple pour la musique ou les Amis proches."]),
            ("Désinstaller", ["Supprimez Unreel comme n’importe quelle app. Vos réglages, votre série et votre code PIN sont supprimés avec elle. Supprimez aussi l’automatisation dans Raccourcis, pour que toucher Instagram ouvre de nouveau Instagram. Un abonnement continue jusqu’à ce que vous le résiliiez dans Réglages."]),
        ],
    },
    "pt-BR": {
        "title": "Suporte",
        "reply": "Escreva para a gente e responderemos assim que possível.",
        "sections": [
            ("Como parar a proteção?", ["Abra a aba Unreel e toque em “Parar a proteção”. Com o PIN, ela para na hora. Sem ele, ela para 48 horas depois, e você pode cancelar até lá. Quando a proteção parar, apague a automação do Unreel no Atalhos para abrir o Instagram de verdade como antes. O próprio Unreel continua ocultando os Reels."]),
            ("Esqueci o PIN", ["O PIN é da pessoa que o escolheu, e o Unreel guarda só um hash dele, então ninguém consegue consultá-lo, nem a gente. Toque em “Não tenho o PIN” e a mudança que você pediu acontece depois de 48 horas. Remover um PIN que você não sabe funciona do mesmo jeito: depois de 48 horas ele some e você pode definir um novo. Depois de 5 tentativas erradas, o teclado fica bloqueado por uma hora."]),
            ("Como apagar a automação do Atalhos?", ["Abra o app Atalhos, toque em “Automação”, deslize para a esquerda sobre a automação que abre o Unreel e toque em “Apagar”. Enquanto a proteção estiver ativada, o Tempo de Uso continua bloqueando o Instagram de verdade depois de um minuto."]),
            ("Abrir o Instagram nem sempre me leva ao Unreel", ["O redirecionamento é uma automação do Atalhos. No Atalhos, confira se a automação do Instagram está em “Executar Imediatamente” e se a ação dela é “Abrir Unreel”, do Unreel. Na aba Unreel, a linha “Automação” mostra se ela funciona e oferece “Testar de novo” quando não funciona. Se uma automação não rodar, o Tempo de Uso ainda bloqueia o Instagram de verdade depois de um minuto e manda você para o Unreel."]),
            ("O app de verdade do Instagram está bloqueado", ["O Tempo de Uso bloqueia o app depois de cerca de um minuto de uso e manda você para o Unreel, onde o Instagram funciona sem Reels. Enquanto ele está bloqueado, as notificações do Instagram ficam pausadas, e o bloqueio sai quando a automação roda de novo."]),
            ("Restaurar compras", ["Em um iPhone novo, ou depois de reinstalar o Unreel, toque em “Restaurar compras” na tela de planos. Use a mesma Conta Apple da compra."]),
            ("Cancelar ou mudar uma assinatura", ["A Apple gerencia as assinaturas. No iPhone, abra Ajustes, toque no seu nome e depois em Assinaturas, ou abra [[apps.apple.com/account/subscriptions|SUBS]]. Cancele pelo menos 24 horas antes do fim do período atual para não ser cobrado de novo. Apagar o Unreel não cancela a assinatura."]),
            ("O que o Unreel não faz", ["O Unreel mostra o site do Instagram, então chamadas, Live, Repost e música nos posts não estão lá, porque só existem no app do Instagram. No iOS 26 ou posterior, “Postar no Instagram” na aba Unreel abre o app de verdade do Instagram por 15 minutos, até duas vezes por dia, para coisas como música ou Melhores Amigos."]),
            ("Desinstalar", ["Apague o Unreel como qualquer outro app. Seus ajustes, sua sequência e seu PIN vão junto. Apague também a automação no Atalhos, para que tocar no Instagram abra o Instagram de novo. A assinatura continua até você cancelar em Ajustes."]),
        ],
    },
}
