///
/// Generated file. Do not edit.
///
// coverage:ignore-file
// ignore_for_file: type=lint, unused_import
// dart format off

import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:slang/generated.dart';
import 'strings.g.dart';

// Path: <root>
class TranslationsIt extends Translations with BaseTranslations<AppLocale, Translations> {
	/// You can call this constructor and build your own translation instance of this locale.
	/// Constructing via the enum [AppLocale.build] is preferred.
	TranslationsIt({Map<String, Node>? overrides, PluralResolver? cardinalResolver, PluralResolver? ordinalResolver, TranslationMetadata<AppLocale, Translations>? meta})
		: assert(overrides == null, 'Set "translation_overrides: true" in order to enable this feature.'),
		  $meta = meta ?? TranslationMetadata(
		    locale: AppLocale.it,
		    overrides: overrides ?? {},
		    cardinalResolver: cardinalResolver,
		    ordinalResolver: ordinalResolver,
		  ),
		  super(cardinalResolver: cardinalResolver, ordinalResolver: ordinalResolver) {
		super.$meta.setFlatMapFunction($meta.getTranslation); // copy base translations to super.$meta
		$meta.setFlatMapFunction(_flatMapFunction);
	}

	/// Metadata for the translations of <it>.
	@override final TranslationMetadata<AppLocale, Translations> $meta;

	/// Access flat map
	@override dynamic operator[](String key) => $meta.getTranslation(key) ?? super.$meta.getTranslation(key);

	late final TranslationsIt _root = this; // ignore: unused_field

	@override 
	TranslationsIt $copyWith({TranslationMetadata<AppLocale, Translations>? meta}) => TranslationsIt(meta: meta ?? this.$meta);

	// Translations
	@override late final _Translations$app$it app = _Translations$app$it._(_root);
	@override late final _Translations$theme$it theme = _Translations$theme$it._(_root);
	@override late final _Translations$common$it common = _Translations$common$it._(_root);
	@override late final _Translations$lightningAddress$it lightningAddress = _Translations$lightningAddress$it._(_root);
	@override late final _Translations$nfc$it nfc = _Translations$nfc$it._(_root);
	@override late final _Translations$offers$it offers = _Translations$offers$it._(_root);
	@override late final _Translations$reservations$it reservations = _Translations$reservations$it._(_root);
	@override late final _Translations$exchange$it exchange = _Translations$exchange$it._(_root);
	@override late final _Translations$coordinator$it coordinator = _Translations$coordinator$it._(_root);
	@override late final _Translations$disputeChat$it disputeChat = _Translations$disputeChat$it._(_root);
	@override late final _Translations$receivingInvoice$it receivingInvoice = _Translations$receivingInvoice$it._(_root);
	@override late final _Translations$maker$it maker = _Translations$maker$it._(_root);
	@override late final _Translations$taker$it taker = _Translations$taker$it._(_root);
	@override late final _Translations$twint$it twint = _Translations$twint$it._(_root);
	@override late final _Translations$blik$it blik = _Translations$blik$it._(_root);
	@override late final _Translations$home$it home = _Translations$home$it._(_root);
	@override late final _Translations$onboarding$it onboarding = _Translations$onboarding$it._(_root);
	@override late final _Translations$nekoInfo$it nekoInfo = _Translations$nekoInfo$it._(_root);
	@override late final _Translations$generateNewKey$it generateNewKey = _Translations$generateNewKey$it._(_root);
	@override late final _Translations$backup$it backup = _Translations$backup$it._(_root);
	@override late final _Translations$restore$it restore = _Translations$restore$it._(_root);
	@override late final _Translations$system$it system = _Translations$system$it._(_root);
	@override late final _Translations$myOffers$it myOffers = _Translations$myOffers$it._(_root);
	@override late final _Translations$landing$it landing = _Translations$landing$it._(_root);
	@override late final _Translations$faq$it faq = _Translations$faq$it._(_root);
	@override late final _Translations$settings$it settings = _Translations$settings$it._(_root);
	@override late final _Translations$notificationSettings$it notificationSettings = _Translations$notificationSettings$it._(_root);
	@override late final _Translations$wallet$it wallet = _Translations$wallet$it._(_root);
	@override late final _Translations$nwc$it nwc = _Translations$nwc$it._(_root);
	@override late final _Translations$nekoManagement$it nekoManagement = _Translations$nekoManagement$it._(_root);
	@override late final _Translations$relays$it relays = _Translations$relays$it._(_root);
	@override late final _Translations$offerNotifications$it offerNotifications = _Translations$offerNotifications$it._(_root);
	@override late final _Translations$altstore$it altstore = _Translations$altstore$it._(_root);
	@override late final _Translations$takerBond$it takerBond = _Translations$takerBond$it._(_root);
}

// Path: app
class _Translations$app$it extends Translations$app$en {
	_Translations$app$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String title({required Object app}) => '${app}';
	@override String get greeting => 'Ciao!';
	@override String get changelog => 'Registro modifiche';
}

// Path: theme
class _Translations$theme$it extends Translations$theme$en {
	_Translations$theme$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get switchToLight => 'Passa al tema chiaro';
	@override String get switchToDark => 'Passa al tema scuro';
	@override String get openNostr => 'Apri il profilo Nostr';
}

// Path: common
class _Translations$common$it extends Translations$common$en {
	_Translations$common$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get sk_atms => 'codice ATM';
	@override String get code => 'codice';
	@override late final _Translations$common$buttons$it buttons = _Translations$common$buttons$it._(_root);
	@override late final _Translations$common$labels$it labels = _Translations$common$labels$it._(_root);
	@override late final _Translations$common$notifications$it notifications = _Translations$common$notifications$it._(_root);
	@override late final _Translations$common$clipboard$it clipboard = _Translations$common$clipboard$it._(_root);
	@override late final _Translations$common$actions$it actions = _Translations$common$actions$it._(_root);
}

// Path: lightningAddress
class _Translations$lightningAddress$it extends Translations$lightningAddress$en {
	_Translations$lightningAddress$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override late final _Translations$lightningAddress$labels$it labels = _Translations$lightningAddress$labels$it._(_root);
	@override late final _Translations$lightningAddress$prompts$it prompts = _Translations$lightningAddress$prompts$it._(_root);
	@override late final _Translations$lightningAddress$feedback$it feedback = _Translations$lightningAddress$feedback$it._(_root);
	@override late final _Translations$lightningAddress$errors$it errors = _Translations$lightningAddress$errors$it._(_root);
}

// Path: nfc
class _Translations$nfc$it extends Translations$nfc$en {
	_Translations$nfc$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override late final _Translations$nfc$actions$it actions = _Translations$nfc$actions$it._(_root);
	@override late final _Translations$nfc$prompts$it prompts = _Translations$nfc$prompts$it._(_root);
	@override late final _Translations$nfc$feedback$it feedback = _Translations$nfc$feedback$it._(_root);
	@override late final _Translations$nfc$errors$it errors = _Translations$nfc$errors$it._(_root);
}

// Path: offers
class _Translations$offers$it extends Translations$offers$en {
	_Translations$offers$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override late final _Translations$offers$takerBank$it takerBank = _Translations$offers$takerBank$it._(_root);
	@override late final _Translations$offers$details$it details = _Translations$offers$details$it._(_root);
	@override late final _Translations$offers$labels$it labels = _Translations$offers$labels$it._(_root);
	@override late final _Translations$offers$tooltips$it tooltips = _Translations$offers$tooltips$it._(_root);
	@override late final _Translations$offers$actions$it actions = _Translations$offers$actions$it._(_root);
	@override late final _Translations$offers$status$it status = _Translations$offers$status$it._(_root);
	@override late final _Translations$offers$statusMessages$it statusMessages = _Translations$offers$statusMessages$it._(_root);
	@override late final _Translations$offers$progress$it progress = _Translations$offers$progress$it._(_root);
	@override late final _Translations$offers$errors$it errors = _Translations$offers$errors$it._(_root);
	@override late final _Translations$offers$success$it success = _Translations$offers$success$it._(_root);
}

// Path: reservations
class _Translations$reservations$it extends Translations$reservations$en {
	_Translations$reservations$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override late final _Translations$reservations$actions$it actions = _Translations$reservations$actions$it._(_root);
	@override late final _Translations$reservations$feedback$it feedback = _Translations$reservations$feedback$it._(_root);
	@override late final _Translations$reservations$errors$it errors = _Translations$reservations$errors$it._(_root);
}

// Path: exchange
class _Translations$exchange$it extends Translations$exchange$en {
	_Translations$exchange$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override late final _Translations$exchange$labels$it labels = _Translations$exchange$labels$it._(_root);
	@override late final _Translations$exchange$feedback$it feedback = _Translations$exchange$feedback$it._(_root);
	@override late final _Translations$exchange$errors$it errors = _Translations$exchange$errors$it._(_root);
}

// Path: coordinator
class _Translations$coordinator$it extends Translations$coordinator$en {
	_Translations$coordinator$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override late final _Translations$coordinator$bolt12$it bolt12 = _Translations$coordinator$bolt12$it._(_root);
	@override String get title => 'Coordinatori';
	@override late final _Translations$coordinator$info$it info = _Translations$coordinator$info$it._(_root);
	@override late final _Translations$coordinator$selector$it selector = _Translations$coordinator$selector$it._(_root);
	@override late final _Translations$coordinator$dialog$it dialog = _Translations$coordinator$dialog$it._(_root);
	@override late final _Translations$coordinator$details$it details = _Translations$coordinator$details$it._(_root);
	@override late final _Translations$coordinator$coldStart$it coldStart = _Translations$coordinator$coldStart$it._(_root);
	@override late final _Translations$coordinator$management$it management = _Translations$coordinator$management$it._(_root);
}

// Path: disputeChat
class _Translations$disputeChat$it extends Translations$disputeChat$en {
	_Translations$disputeChat$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get viewHistory => 'Visualizza cronologia disputa';
	@override String get historyTitle => 'Cronologia disputa';
	@override String get ruledForMaker => 'Decisione a favore del Maker';
	@override String get ruledForTaker => 'Decisione a favore del Taker';
	@override String get legacyChannel => 'Canale di compatibilità NIP-04 legacy';
	@override String get privateConversation => 'Conversazione privata con il coordinatore';
	@override String get noMessages => 'Ancora nessun messaggio.';
	@override String get replyHint => 'Rispondi qui';
	@override String get readOnly => 'La cronologia di questa controversia risolta è in sola lettura.';
	@override late final _Translations$disputeChat$evidenceDeadline$it evidenceDeadline = _Translations$disputeChat$evidenceDeadline$it._(_root);
	@override late final _Translations$disputeChat$tooltips$it tooltips = _Translations$disputeChat$tooltips$it._(_root);
	@override late final _Translations$disputeChat$errors$it errors = _Translations$disputeChat$errors$it._(_root);
}

// Path: receivingInvoice
class _Translations$receivingInvoice$it extends Translations$receivingInvoice$en {
	_Translations$receivingInvoice$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override late final _Translations$receivingInvoice$errors$it errors = _Translations$receivingInvoice$errors$it._(_root);
}

// Path: maker
class _Translations$maker$it extends Translations$maker$en {
	_Translations$maker$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override late final _Translations$maker$refundInvoice$it refundInvoice = _Translations$maker$refundInvoice$it._(_root);
	@override late final _Translations$maker$roleSelection$it roleSelection = _Translations$maker$roleSelection$it._(_root);
	@override late final _Translations$maker$amountForm$it amountForm = _Translations$maker$amountForm$it._(_root);
	@override late final _Translations$maker$payInvoice$it payInvoice = _Translations$maker$payInvoice$it._(_root);
	@override late final _Translations$maker$waitTaker$it waitTaker = _Translations$maker$waitTaker$it._(_root);
	@override late final _Translations$maker$waitForBlik$it waitForBlik = _Translations$maker$waitForBlik$it._(_root);
	@override late final _Translations$maker$confirmPayment$it confirmPayment = _Translations$maker$confirmPayment$it._(_root);
	@override late final _Translations$maker$invalidBlik$it invalidBlik = _Translations$maker$invalidBlik$it._(_root);
	@override late final _Translations$maker$conflict$it conflict = _Translations$maker$conflict$it._(_root);
	@override late final _Translations$maker$success$it success = _Translations$maker$success$it._(_root);
}

// Path: taker
class _Translations$taker$it extends Translations$taker$en {
	_Translations$taker$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override late final _Translations$taker$waitConfirmation$it waitConfirmation = _Translations$taker$waitConfirmation$it._(_root);
	@override late final _Translations$taker$roleSelection$it roleSelection = _Translations$taker$roleSelection$it._(_root);
	@override late final _Translations$taker$progress$it progress = _Translations$taker$progress$it._(_root);
	@override late final _Translations$taker$submitBlik$it submitBlik = _Translations$taker$submitBlik$it._(_root);
	@override late final _Translations$taker$criticalCodeDecision$it criticalCodeDecision = _Translations$taker$criticalCodeDecision$it._(_root);
	@override late final _Translations$taker$conflict$it conflict = _Translations$taker$conflict$it._(_root);
	@override late final _Translations$taker$dispute$it dispute = _Translations$taker$dispute$it._(_root);
}

// Path: twint
class _Translations$twint$it extends Translations$twint$en {
	_Translations$twint$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override late final _Translations$twint$shop$it shop = _Translations$twint$shop$it._(_root);
	@override late final _Translations$twint$scanner$it scanner = _Translations$twint$scanner$it._(_root);
	@override late final _Translations$twint$flow$it flow = _Translations$twint$flow$it._(_root);
	@override late final _Translations$twint$waitConfirmation$it waitConfirmation = _Translations$twint$waitConfirmation$it._(_root);
	@override late final _Translations$twint$paymentProcess$it paymentProcess = _Translations$twint$paymentProcess$it._(_root);
	@override late final _Translations$twint$paymentFailed$it paymentFailed = _Translations$twint$paymentFailed$it._(_root);
	@override late final _Translations$twint$paymentSuccess$it paymentSuccess = _Translations$twint$paymentSuccess$it._(_root);
	@override late final _Translations$twint$invalidBlik$it invalidBlik = _Translations$twint$invalidBlik$it._(_root);
	@override late final _Translations$twint$conflict$it conflict = _Translations$twint$conflict$it._(_root);
}

// Path: blik
class _Translations$blik$it extends Translations$blik$en {
	_Translations$blik$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override late final _Translations$blik$instructions$it instructions = _Translations$blik$instructions$it._(_root);
}

// Path: home
class _Translations$home$it extends Translations$home$en {
	_Translations$home$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override late final _Translations$home$notifications$it notifications = _Translations$home$notifications$it._(_root);
	@override late final _Translations$home$statistics$it statistics = _Translations$home$statistics$it._(_root);
}

// Path: onboarding
class _Translations$onboarding$it extends Translations$onboarding$en {
	_Translations$onboarding$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Scegli il tuo mercato';
	@override String get subtitle => 'Seleziona il paese e il sistema di pagamento che userai. Puoi cambiarlo in qualsiasi momento nelle Impostazioni.';
}

// Path: nekoInfo
class _Translations$nekoInfo$it extends Translations$nekoInfo$en {
	_Translations$nekoInfo$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Cos\'è un Neko?';
	@override String description({required Object app}) => 'Il tuo Neko è la tua identità per usare ${app}. È composto da una chiave privata e pubblica per garantire una comunicazione crittograficamente sicura con il coordinatore.\n\nPer garantire maggiore anonimato, si consiglia di usare un nuovo Neko per ogni offerta.\n\n⚠️ IMPORTANTE: La tua chiave privata è memorizzata solo sul tuo dispositivo (lato client). È fondamentale fare il backup della tua chiave privata, poiché perderla potrebbe impedirti di risolvere dispute e recuperare i tuoi fondi.';
	@override String get backupWarning => 'Ricorda di fare il backup del tuo Neko';
}

// Path: generateNewKey
class _Translations$generateNewKey$it extends Translations$generateNewKey$en {
	_Translations$generateNewKey$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Nuovo';
	@override String get description => 'Sei sicuro di voler generare un nuovo Neko? Quello attuale andrà perso per sempre se non ne hai fatto il backup.';
	@override late final _Translations$generateNewKey$buttons$it buttons = _Translations$generateNewKey$buttons$it._(_root);
	@override late final _Translations$generateNewKey$errors$it errors = _Translations$generateNewKey$errors$it._(_root);
	@override late final _Translations$generateNewKey$feedback$it feedback = _Translations$generateNewKey$feedback$it._(_root);
	@override late final _Translations$generateNewKey$tooltips$it tooltips = _Translations$generateNewKey$tooltips$it._(_root);
}

// Path: backup
class _Translations$backup$it extends Translations$backup$en {
	_Translations$backup$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Backup';
	@override String get description => 'Questa è la tua chiave privata. Protegge la comunicazione con il coordinatore. Non rivelarla mai a nessuno. Fai il backup in un luogo sicuro per prevenire problemi durante le dispute.';
	@override late final _Translations$backup$feedback$it feedback = _Translations$backup$feedback$it._(_root);
	@override late final _Translations$backup$tooltips$it tooltips = _Translations$backup$tooltips$it._(_root);
}

// Path: restore
class _Translations$restore$it extends Translations$restore$en {
	_Translations$restore$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Ripristina';
	@override late final _Translations$restore$labels$it labels = _Translations$restore$labels$it._(_root);
	@override late final _Translations$restore$buttons$it buttons = _Translations$restore$buttons$it._(_root);
	@override late final _Translations$restore$errors$it errors = _Translations$restore$errors$it._(_root);
	@override late final _Translations$restore$feedback$it feedback = _Translations$restore$feedback$it._(_root);
	@override late final _Translations$restore$tooltips$it tooltips = _Translations$restore$tooltips$it._(_root);
}

// Path: system
class _Translations$system$it extends Translations$system$en {
	_Translations$system$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get loadingPublicKey => 'Caricamento della tua chiave pubblica...';
	@override late final _Translations$system$errors$it errors = _Translations$system$errors$it._(_root);
	@override late final _Translations$system$blik$it blik = _Translations$system$blik$it._(_root);
}

// Path: myOffers
class _Translations$myOffers$it extends Translations$myOffers$en {
	_Translations$myOffers$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Le mie offerte';
	@override String get empty => 'Nessuna offerta.';
	@override String get unknownCoordinator => 'Coordinatore sconosciuto';
	@override String get menuLabel => 'Le mie offerte';
	@override late final _Translations$myOffers$filter$it filter = _Translations$myOffers$filter$it._(_root);
	@override late final _Translations$myOffers$details$it details = _Translations$myOffers$details$it._(_root);
}

// Path: landing
class _Translations$landing$it extends Translations$landing$en {
	_Translations$landing$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String mainTitle({required Object code}) => 'Il tuo ponte ${code} ⇄ bitcoin';
	@override String subtitle({required Object code}) => 'Paga o vendi il tuo ${code} con bitcoin';
	@override String get partnership => 'partnership';
	@override late final _Translations$landing$actions$it actions = _Translations$landing$actions$it._(_root);
}

// Path: faq
class _Translations$faq$it extends Translations$faq$en {
	_Translations$faq$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get screenTitle => 'FAQ';
	@override String get tooltip => 'FAQ';
}

// Path: settings
class _Translations$settings$it extends Translations$settings$en {
	_Translations$settings$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Impostazioni';
	@override late final _Translations$settings$coordinatorConsole$it coordinatorConsole = _Translations$settings$coordinatorConsole$it._(_root);
	@override late final _Translations$settings$offerCreation$it offerCreation = _Translations$settings$offerCreation$it._(_root);
	@override late final _Translations$settings$display$it display = _Translations$settings$display$it._(_root);
	@override late final _Translations$settings$paymentSystem$it paymentSystem = _Translations$settings$paymentSystem$it._(_root);
}

// Path: notificationSettings
class _Translations$notificationSettings$it extends Translations$notificationSettings$en {
	_Translations$notificationSettings$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Notifiche';
	@override String get androidOnly => 'Le notifiche in background sono attualmente supportate solo su Android.';
	@override late final _Translations$notificationSettings$newOfferAlerts$it newOfferAlerts = _Translations$notificationSettings$newOfferAlerts$it._(_root);
	@override late final _Translations$notificationSettings$activeOfferAlerts$it activeOfferAlerts = _Translations$notificationSettings$activeOfferAlerts$it._(_root);
}

// Path: wallet
class _Translations$wallet$it extends Translations$wallet$en {
	_Translations$wallet$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override late final _Translations$wallet$details$it details = _Translations$wallet$details$it._(_root);
	@override String get title => 'Portafoglio';
	@override String get description => 'Gestisci le impostazioni del tuo portafoglio Lightning';
	@override late final _Translations$wallet$missingReceiving$it missingReceiving = _Translations$wallet$missingReceiving$it._(_root);
	@override late final _Translations$wallet$incompatibleReceiving$it incompatibleReceiving = _Translations$wallet$incompatibleReceiving$it._(_root);
}

// Path: nwc
class _Translations$nwc$it extends Translations$nwc$en {
	_Translations$nwc$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Nostr Wallet Connect (NWC)';
	@override String get description => 'Connetti il tuo portafoglio Lightning tramite NWC';
	@override late final _Translations$nwc$labels$it labels = _Translations$nwc$labels$it._(_root);
	@override late final _Translations$nwc$prompts$it prompts = _Translations$nwc$prompts$it._(_root);
	@override late final _Translations$nwc$actions$it actions = _Translations$nwc$actions$it._(_root);
	@override late final _Translations$nwc$feedback$it feedback = _Translations$nwc$feedback$it._(_root);
	@override late final _Translations$nwc$errors$it errors = _Translations$nwc$errors$it._(_root);
	@override late final _Translations$nwc$time$it time = _Translations$nwc$time$it._(_root);
}

// Path: nekoManagement
class _Translations$nekoManagement$it extends Translations$nekoManagement$en {
	_Translations$nekoManagement$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Neko';
}

// Path: relays
class _Translations$relays$it extends Translations$relays$en {
	_Translations$relays$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Relay';
	@override String get coordinatorRelays => 'Relay del coordinatore';
	@override String get discoveryRelays => 'Relay di scoperta';
	@override late final _Translations$relays$status$it status = _Translations$relays$status$it._(_root);
	@override late final _Translations$relays$popup$it popup = _Translations$relays$popup$it._(_root);
}

// Path: offerNotifications
class _Translations$offerNotifications$it extends Translations$offerNotifications$en {
	_Translations$offerNotifications$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override late final _Translations$offerNotifications$activeService$it activeService = _Translations$offerNotifications$activeService$it._(_root);
	@override late final _Translations$offerNotifications$activeOfferService$it activeOfferService = _Translations$offerNotifications$activeOfferService$it._(_root);
	@override late final _Translations$offerNotifications$funded$it funded = _Translations$offerNotifications$funded$it._(_root);
	@override late final _Translations$offerNotifications$reserved$it reserved = _Translations$offerNotifications$reserved$it._(_root);
	@override late final _Translations$offerNotifications$blikReady$it blikReady = _Translations$offerNotifications$blikReady$it._(_root);
	@override late final _Translations$offerNotifications$newOffer$it newOffer = _Translations$offerNotifications$newOffer$it._(_root);
	@override late final _Translations$offerNotifications$categories$it categories = _Translations$offerNotifications$categories$it._(_root);
	@override late final _Translations$offerNotifications$blikPendingReminder$it blikPendingReminder = _Translations$offerNotifications$blikPendingReminder$it._(_root);
	@override late final _Translations$offerNotifications$takerCharged$it takerCharged = _Translations$offerNotifications$takerCharged$it._(_root);
	@override late final _Translations$offerNotifications$invalidBlik$it invalidBlik = _Translations$offerNotifications$invalidBlik$it._(_root);
	@override late final _Translations$offerNotifications$takerPaid$it takerPaid = _Translations$offerNotifications$takerPaid$it._(_root);
}

// Path: altstore
class _Translations$altstore$it extends Translations$altstore$en {
	_Translations$altstore$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get dialogTitle => 'AltStore Non Installato';
	@override String get step1Title => 'Scarica e installa AltStore PAL';
	@override String get step1Button => 'altstore.io/download';
	@override String get step1Warning => 'Hai bisogno di Safari per installare AltStore PAL!';
	@override String step2Title({required Object app}) => 'Installa ${app}';
	@override String step2Button({required Object app}) => 'Installa ${app}';
	@override String get step2Fallback => 'Non funziona? Incolla la sorgente in AltStore';
	@override String approvalNotice({required Object app, required Object paymentSystem}) => '${app} è in attesa dell\'approvazione iOS di Apple. Nel frattempo, installa BitBlik: stesso codice, supporta ${paymentSystem}. Cambia paese/sistema di pagamento nelle Impostazioni.';
}

// Path: takerBond
class _Translations$takerBond$it extends Translations$takerBond$en {
	_Translations$takerBond$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Cauzione richiesta';
	@override String get why => 'Blocca una piccola cauzione per riservare questa offerta. Con un buono storico presso questo coordinatore non servirà più.';
	@override String get returned => 'Ti viene restituita dopo uno scambio riuscito.';
	@override String get lost => 'La perdi se annulli, se scade il tempo o se perdi una controversia.';
	@override String get ready => 'Appena arriva la cauzione, l\'offerta è riservata e il tempo inizia a scorrere. Tieni pronta la tua app bancaria.';
	@override String payWith({required Object wallet}) => 'Paga con ${wallet}';
	@override String get paying => 'Pagamento in corso…';
	@override String get autoPay => 'Paga le cauzioni automaticamente';
	@override String waiting({required Object time}) => 'In attesa della cauzione, restano ${time}';
	@override String get ended => 'Questa offerta non è più disponibile: il tempo è scaduto o qualcuno è stato più veloce. Se hai pagato, la cauzione ti viene restituita.';
	@override String get takenTitle => 'Qualcuno è stato più veloce';
	@override String get takenBody => 'Un altro taker ha prenotato questa offerta prima di te.';
	@override String get timeUpTitle => 'Tempo scaduto';
	@override String get timeUpBody => 'La cauzione non è arrivata in tempo, quindi l\'offerta non è stata prenotata.';
	@override String get closedTitle => 'Offerta chiusa';
	@override String get closedBody => 'Questa offerta non è più disponibile.';
	@override String get ifPaid => 'La tua richiesta di cauzione è stata annullata. Se hai già pagato, i sats tornano automaticamente nel tuo portafoglio.';
	@override String get fasterHint => 'Vuoi essere più veloce la prossima volta? Lascia che l\'app paghi le cauzioni automaticamente da un portafoglio collegato.';
	@override String get fasterSetUp => 'Configura il pagamento automatico';
	@override late final _Translations$takerBond$result$it result = _Translations$takerBond$result$it._(_root);
	@override String get back => 'Torna alle offerte';
	@override String get noWallet => 'Nessun portafoglio in grado di pagare è collegato. Collegane uno o paga da un\'altra app.';
	@override String paymentFailed({required Object details}) => 'Il pagamento non è riuscito: ${details}';
	@override String get settingsTitle => 'Cauzione del taker';
	@override String get settingsIntro => 'I coordinatori possono chiedere ai taker una cauzione rimborsabile prima di riservare un\'offerta.';
	@override String autoPayDescription({required Object percent}) => 'Riservando un\'offerta la cauzione viene pagata subito, senza chiedere. Sopra il ${percent}% dell\'offerta viene sempre chiesta conferma.';
	@override String get payFrom => 'Paga da';
	@override String get defaultWallet => 'Portafoglio di spesa predefinito';
	@override String loseTitle({required Object amount}) => 'Perderai ${amount}';
	@override String get loseBody => 'Se lasci questa offerta adesso, il coordinatore trattiene la tua cauzione.';
	@override String get loseReview => 'Se il codice non ha funzionato non per colpa tua, puoi annullare e chiedere una verifica al coordinatore. Una persona deciderà se restituirti la cauzione.';
	@override String get stay => 'Tieni l\'offerta';
	@override String get cancelAndReview => 'Annulla e chiedi una verifica';
	@override String get cancelAndLose => 'Annulla e perdi la cauzione';
	@override String noticeKept({required Object amount}) => 'La tua cauzione di ${amount} è stata trattenuta. Chiedi una verifica';
	@override String noticeInReview({required Object amount}) => 'La tua cauzione di ${amount} è in verifica';
	@override String noticeReturning({required Object amount}) => 'La tua cauzione di ${amount} ti viene restituita';
	@override String get reviewTitle => 'Verifica della cauzione';
	@override String get reviewIntro => 'Spiega cosa è successo. Il coordinatore lo legge e decide se restituirti la cauzione. Puoi chiederlo una sola volta. Dopo l\'invio potrai aggiungere screenshot.';
	@override String get reviewHint => 'Cosa è successo?';
	@override String get reviewSend => 'Invia';
	@override String reviewWaiting({required Object date}) => 'Il coordinatore decide entro il ${date}. Altrimenti la cauzione resta trattenuta. Aggiungi qui sotto uno screenshot del codice o dell\'errore e torna a controllare se ci sono domande.';
	@override String get reviewReturned => 'Il coordinatore ti restituisce la cauzione. L\'app la incassa sul tuo portafoglio; fino ad allora tienila installata.';
	@override String get reviewOver => 'Non c\'è altro da fare. Questa cauzione è definita.';
	@override String get makerNoteTitle => 'Il codice non ha funzionato?';
	@override String get makerNoteHint => 'Cosa è successo? (facoltativo)';
	@override String get makerNoteHelp => 'Lo vede solo il coordinatore. Aiuta se il taker chiede indietro la cauzione.';
	@override String get makerNoteConfirm => 'Sì, non è valido';
	@override String get autoPayHint => 'Più veloce la prossima volta: la cauzione viene pagata appena prenoti. Torna in questo portafoglio dopo uno scambio riuscito.';
	@override String get tipTitle => 'Più veloce la prossima volta';
	@override String get tipConnect => 'Collega un portafoglio che può pagare e l\'app pagherà la cauzione appena prenoti. Nessun codice da scansionare e meno rischio che qualcun altro sia più veloce.';
	@override String get tipSetUp => 'Configura ora (chiude questa cauzione)';
}

// Path: common.buttons
class _Translations$common$buttons$it extends Translations$common$buttons$en {
	_Translations$common$buttons$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get cancel => 'Annulla';
	@override String get save => 'Salva';
	@override String get done => 'Fatto';
	@override String get retry => 'Riprova';
	@override String get goHome => 'Vai alla Home';
	@override String get saveAndContinue => 'Salva e Continua';
	@override String get reveal => 'Mostra';
	@override String get hide => 'Nascondi';
	@override String get copy => 'Copia';
	@override String get close => 'Chiudi';
	@override String get restore => 'Ripristina';
	@override String get faq => 'FAQ';
}

// Path: common.labels
class _Translations$common$labels$it extends Translations$common$labels$en {
	_Translations$common$labels$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String amount({required Object currency}) => 'Importo (${currency})';
	@override String status({required Object status}) => 'Stato: ${status}';
	@override String role({required Object role}) => 'Ruolo: ${role}';
}

// Path: common.notifications
class _Translations$common$notifications$it extends Translations$common$notifications$en {
	_Translations$common$notifications$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get success => 'Successo';
	@override String get error => 'Errore';
	@override String get loading => 'Caricamento...';
}

// Path: common.clipboard
class _Translations$common$clipboard$it extends Translations$common$clipboard$en {
	_Translations$common$clipboard$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get copyToClipboard => 'Copia negli appunti';
	@override String get pasteFromClipboard => 'Incolla dagli appunti';
	@override String get copied => 'Copiato negli appunti!';
}

// Path: common.actions
class _Translations$common$actions$it extends Translations$common$actions$en {
	_Translations$common$actions$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get cancelAndReturnToOffers => 'Annulla e torna alle offerte';
	@override String get cancelAndReturnHome => 'Annulla e torna alla Home';
}

// Path: lightningAddress.labels
class _Translations$lightningAddress$labels$it extends Translations$lightningAddress$labels$en {
	_Translations$lightningAddress$labels$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get address => 'Indirizzo Lightning (LNURL)';
	@override String get hint => 'utente@dominio.com';
	@override String short({required Object address}) => 'Indirizzo Lightning: ${address}';
	@override String get receivingAddress => 'Il tuo indirizzo di ricezione:';
}

// Path: lightningAddress.prompts
class _Translations$lightningAddress$prompts$it extends Translations$lightningAddress$prompts$en {
	_Translations$lightningAddress$prompts$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get enter => 'Inserisci il tuo indirizzo Lightning per continuare';
	@override String get edit => 'Modifica';
	@override String get invalid => 'Inserisci un indirizzo Lightning valido';
	@override String get required => 'L\'indirizzo Lightning è obbligatorio.';
	@override String get enterToTakeOffer => 'Devi impostare un indirizzo Lightning per accettare un\'offerta.';
	@override String get missing => 'Indirizzo Lightning mancante. Aggiungine uno per poter accettare offerte.';
	@override String get add => 'Aggiungi';
	@override String get delete => 'Elimina';
	@override String get confirmDelete => 'Sei sicuro di voler eliminare il tuo indirizzo Lightning?';
	@override String get howToGet => 'Non hai ancora un indirizzo Lightning? Scopri come ottenerne uno!';
	@override String get learnMore => 'Scopri di più sull\'indirizzo Lightning';
}

// Path: lightningAddress.feedback
class _Translations$lightningAddress$feedback$it extends Translations$lightningAddress$feedback$en {
	_Translations$lightningAddress$feedback$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get saved => 'Indirizzo Lightning salvato!';
	@override String get updated => 'Indirizzo Lightning aggiornato!';
	@override String get valid => 'Indirizzo Lightning valido';
}

// Path: lightningAddress.errors
class _Translations$lightningAddress$errors$it extends Translations$lightningAddress$errors$en {
	_Translations$lightningAddress$errors$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String saving({required Object details}) => 'Errore nel salvataggio dell\'indirizzo: ${details}';
	@override String loading({required Object details}) => 'Errore nel caricamento dell\'indirizzo Lightning: ${details}';
}

// Path: nfc.actions
class _Translations$nfc$actions$it extends Translations$nfc$actions$en {
	_Translations$nfc$actions$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get scan => 'Scansiona NFC';
	@override String get addWallet => 'Aggiungi wallet';
}

// Path: nfc.prompts
class _Translations$nfc$prompts$it extends Translations$nfc$prompts$en {
	_Translations$nfc$prompts$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get addTitle => 'Aggiungere il wallet Lightning?';
	@override String addMessage({required Object address}) => 'Trovato questo indirizzo Lightning su un tag NFC: ${address}\n\nVuoi aggiungerlo come wallet LNURL?';
}

// Path: nfc.feedback
class _Translations$nfc$feedback$it extends Translations$nfc$feedback$en {
	_Translations$nfc$feedback$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get readyToScan => 'Avvicina il telefono al tag NFC';
	@override String get alreadyScanning => 'Scansione NFC già in corso';
	@override String get alreadyAdded => 'Questo indirizzo Lightning è già configurato';
	@override String get walletAdded => 'Wallet Lightning aggiunto dal tag NFC';
}

// Path: nfc.errors
class _Translations$nfc$errors$it extends Translations$nfc$errors$en {
	_Translations$nfc$errors$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get disabled => 'NFC disattivato su questo dispositivo';
	@override String get unsupported => 'NFC non disponibile su questo dispositivo';
	@override String reading({required Object details}) => 'Scansione NFC non riuscita: ${details}';
}

// Path: offers.takerBank
class _Translations$offers$takerBank$it extends Translations$offers$takerBank$en {
	_Translations$offers$takerBank$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'In quale app bancaria genererai il codice?';
	@override String get subtitle => 'Il maker può prelevare al bancomat di una qualsiasi di queste banche. Scegli la banca nella cui app genererai il codice.';
	@override String validity({required Object minutes}) => 'Codice valido ${minutes} min';
}

// Path: offers.details
class _Translations$offers$details$it extends Translations$offers$details$en {
	_Translations$offers$details$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get yourOffer => 'La tua offerta:';
	@override String get selectedOffer => 'Offerta:';
	@override String get activeOffer => 'Hai un\'offerta attiva:';
	@override String get finishedOffers => 'Offerte completate';
	@override String get noAvailable => 'Nessuna offerta disponibile.';
	@override String noAvailableTip({required Object app}) => 'Suggerimento: condividi ${app} nella tua community e tra i tuoi amici per aumentare gli ordini su ${app}.';
	@override String get noSuccessfulTrades => 'Nessuna transazione completata.';
	@override String get loadingDetails => 'Caricamento dettagli offerta...';
	@override String amount({required Object amount}) => 'Importo: ${amount} satoshi';
	@override String amountWithCurrency({required Object amount, required Object currency}) => '${amount} ${currency}';
	@override String makerFee({required Object fee}) => 'Commissione: ${fee} sats';
	@override String takerFee({required Object fee}) => 'Commissione: ${fee} sats';
	@override String subtitle({required Object sats, required Object fee, required Object status}) => '${sats} + ${fee} (commissione) satoshi\nStato: ${status}';
	@override String subtitleWithDate({required Object sats, required Object fee, required Object status, required Object date}) => '${sats} + ${fee} (commissione) satoshi\nStato: ${status}\nPagato: ${date}';
	@override String activeSubtitle({required Object status, required Object amount}) => 'Stato: ${status}\nImporto: ${amount} satoshi';
	@override String id({required Object id}) => 'ID Offerta: ${id}...';
	@override String created({required Object dateTime}) => 'Creata: ${dateTime}';
	@override String takenAfter({required Object duration}) => 'Accettata dopo: ${duration}';
	@override String paidAfter({required Object duration}) => 'Pagata dopo: ${duration}';
	@override String get exchangeRate => 'Tasso di Cambio';
	@override String get amountLabel => 'Importo';
	@override String get makerFeeLabel => 'Commissione maker';
	@override String get takerFeeLabel => 'Commissione taker';
	@override String get feeLabel => 'Commissione';
	@override String get statusLabel => 'Stato';
	@override String get youllReceive => 'Riceverai';
	@override String get coordinator => 'Coordinatore';
	@override String get categoryLabel => 'Categoria';
	@override late final _Translations$offers$details$categories$it categories = _Translations$offers$details$categories$it._(_root);
	@override late final _Translations$offers$details$consents$it consents = _Translations$offers$details$consents$it._(_root);
}

// Path: offers.labels
class _Translations$offers$labels$it extends Translations$offers$labels$en {
	_Translations$offers$labels$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get premium => 'Premio';
	@override String premiumBadge({required Object percent}) => '+${percent}% premio';
	@override String get discount => 'Sconto';
	@override String discountBadge({required Object percent}) => '-${percent}% sconto';
}

// Path: offers.tooltips
class _Translations$offers$tooltips$it extends Translations$offers$tooltips$en {
	_Translations$offers$tooltips$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String takerFeeInfo({required Object feePercent}) => 'Il coordinatore applica una commissione taker del ${feePercent}%. Questo include le commissioni di routing Lightning ed è detratto dall\'importo che ricevi';
	@override String get premiumInfoTaker => 'Un premio significa che questa offerta è prezzata sopra il mercato. Per lo stesso importo fiat, il maker blocca meno sat nella fattura hold, quindi paghi sopra il mercato e ricevi meno sat rispetto al tasso di mercato. Il premio massimo è impostato dal coordinatore.';
	@override String get discountInfoTaker => 'Uno sconto significa che questa offerta è prezzata sotto il mercato. Per lo stesso importo fiat, il maker blocca più sat nella fattura hold, quindi ricevi più sat rispetto al tasso di mercato. Lo sconto massimo è impostato dal coordinatore.';
	@override String get ratesFetchedAt => 'Recuperato alle';
	@override String get ratesSources => 'Fonti tasso medio';
}

// Path: offers.actions
class _Translations$offers$actions$it extends Translations$offers$actions$en {
	_Translations$offers$actions$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get take => 'ACCETTA';
	@override String get takeOffer => 'Accetta Offerta';
	@override String resume({required Object code}) => 'INSERISCI ${code}';
	@override String get cancel => 'Annulla offerta';
	@override String get view => 'Visualizza dettagli';
}

// Path: offers.status
class _Translations$offers$status$it extends Translations$offers$status$en {
	_Translations$offers$status$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get created => 'Creata';
	@override String get funded => 'Finanziata';
	@override String get expired => 'Scaduta';
	@override String get cancelled => 'Annullata';
	@override String get reserved => 'Riservata';
	@override String blikReceived({required Object code}) => '${code} Inviato';
	@override String blikSentToMaker({required Object code}) => '${code} Ricevuto';
	@override String expiredBlik({required Object code}) => '${code} Scaduto';
	@override String expiredSentBlik({required Object code}) => '${code} Scaduto';
	@override String get takerCharged => 'Taker Addebitato';
	@override String invalidBlik({required Object code}) => '${code} Non Valido';
	@override String get conflict => 'Conflitto';
	@override String get dispute => 'Disputa';
	@override String get refundedMaker => 'Maker rimborsato';
	@override String get refundingMaker => 'Rimborso del maker';
	@override String get makerConfirmed => 'Confermata';
	@override String get settled => 'Conclusa';
	@override String get payingTaker => 'Pagamento wTaker';
	@override String get takerPaymentFailed => 'Taker s1Pagamento Fallito';
	@override String get takerPaid => 'Taker Pagato';
	@override String get unknownStatus => 'Sconosciuto';
}

// Path: offers.statusMessages
class _Translations$offers$statusMessages$it extends Translations$offers$statusMessages$en {
	_Translations$offers$statusMessages$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get reserved => 'Offerta riservata dal Taker!';
	@override String get cancelled => 'Offerta annullata con successo.';
	@override String get cancelledOrExpired => 'L\'offerta è stata annullata o è scaduta.';
	@override String noLongerAvailable({required Object status}) => 'L\'offerta non è più disponibile (Stato: ${status}).';
}

// Path: offers.progress
class _Translations$offers$progress$it extends Translations$offers$progress$en {
	_Translations$offers$progress$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String waitingForTaker({required Object time}) => 'In attesa del taker: ${time}';
	@override String reserved({required Object seconds}) => 'Riservata: ${seconds} s rimanenti';
	@override String confirming({required Object seconds}) => 'Conferma in corso: ${seconds} s rimanenti';
}

// Path: offers.errors
class _Translations$offers$errors$it extends Translations$offers$errors$en {
	_Translations$offers$errors$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String loading({required Object details}) => 'Errore nel caricamento delle offerte: ${details}';
	@override String loadingDetails({required Object details}) => 'Errore nel caricamento dei dettagli dell\'offerta: ${details}';
	@override String get detailsMissing => 'Errore: Dettagli dell\'offerta mancanti o non validi.';
	@override String get detailsNotLoaded => 'Impossibile caricare i dettagli dell\'offerta.';
	@override String get notFound => 'Errore: Offerta non trovata.';
	@override String get unexpectedState => 'Errore: L\'offerta è in uno stato imprevisto.';
	@override String unexpectedStateWithStatus({required Object status}) => 'L\'offerta è in uno stato imprevisto (${status}). Riprova o contatta l\'assistenza.';
	@override String get invalidStatus => 'L\'offerta ha uno stato non valido.';
	@override String get couldNotIdentify => 'Errore: Impossibile identificare l\'offerta da annullare.';
	@override String cannotBeCancelled({required Object status}) => 'L\'offerta non può essere annullata nello stato attuale (${status}).';
	@override String failedToCancel({required Object details}) => 'Impossibile annullare l\'offerta: ${details}';
	@override String get activeDetailsLost => 'Errore: Dettagli dell\'offerta attiva persi.';
	@override String checkingActive({required Object details}) => 'Errore nel controllo delle offerte attive: ${details}';
	@override String cannotResume({required Object status}) => 'Impossibile riprendere l\'offerta nello stato: ${status}';
	@override String cannotResumeTaker({required Object status}) => 'Impossibile riprendere l\'offerta taker nello stato: ${status}';
	@override String resuming({required Object details}) => 'Errore nel riprendere l\'offerta: ${details}';
	@override String get makerPublicKeyNotFound => 'Chiave pubblica del maker non trovata';
	@override String get takerPublicKeyNotFound => 'Chiave pubblica del taker non trovata.';
	@override String get atmConsentRequired => 'Accetta la condizione sulla commissione ATM prima di prendere questa offerta.';
	@override String get ecommerceConsentRequired => 'Accetta la condizione di restituzione del rimborso ecommerce prima di prendere questa offerta.';
	@override String get cannotTakeOwnOffer => 'Non puoi prendere la tua stessa offerta.';
}

// Path: offers.success
class _Translations$offers$success$it extends Translations$offers$success$en {
	_Translations$offers$success$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Offerta completata';
	@override String get headline => 'Pagamento confermato!';
	@override String get subtitle => 'Il taker verrà pagato ora.';
	@override String get detailsTitle => 'Dettagli offerta:';
	@override String duration({required Object time}) => 'L\'offerta è stata completata in ${time}.';
}

// Path: reservations.actions
class _Translations$reservations$actions$it extends Translations$reservations$actions$en {
	_Translations$reservations$actions$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get cancel => 'Annulla prenotazione';
}

// Path: reservations.feedback
class _Translations$reservations$feedback$it extends Translations$reservations$feedback$en {
	_Translations$reservations$feedback$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get cancelled => 'Prenotazione annullata.';
}

// Path: reservations.errors
class _Translations$reservations$errors$it extends Translations$reservations$errors$en {
	_Translations$reservations$errors$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String cancelling({required Object error}) => 'Impossibile annullare la prenotazione: ${error}';
	@override String failedToReserve({required Object details}) => 'Impossibile riservare l\'offerta: ${details}';
	@override String get failedNoTimestamp => 'Impossibile riservare l\'offerta (timestamp mancante).';
	@override String get timestampMissing => 'Timestamp della prenotazione offerta mancante.';
	@override String notReserved({required Object status}) => 'L\'offerta non è più nello stato riservato (${status}).';
}

// Path: exchange.labels
class _Translations$exchange$labels$it extends Translations$exchange$labels$en {
	_Translations$exchange$labels$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String enterAmount({required Object currency}) => 'Inserisci l\'importo (${currency}) da pagare:';
	@override String equivalent({required Object sats}) => '≈ ${sats} satoshi';
	@override String rate({required Object rate, required Object currency}) => 'Tasso di cambio ≈ ${rate} ${currency}/BTC';
}

// Path: exchange.feedback
class _Translations$exchange$feedback$it extends Translations$exchange$feedback$en {
	_Translations$exchange$feedback$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get fetching => 'Recupero tasso di cambio...';
}

// Path: exchange.errors
class _Translations$exchange$errors$it extends Translations$exchange$errors$en {
	_Translations$exchange$errors$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get fetchingRate => 'Impossibile recuperare il tasso di cambio.';
	@override String get invalidFormat => 'Formato numero non valido';
	@override String get mustBePositive => 'L\'importo deve essere positivo';
	@override String get invalidFeePercentage => 'Percentuale commissione non valida';
	@override String tooLowFiat({required Object minAmount, required Object currency}) => 'L\'importo è troppo basso. Il minimo è ${minAmount} ${currency}.';
	@override String tooHighFiat({required Object maxAmount, required Object currency}) => 'L\'importo è troppo alto. Il massimo è ${maxAmount} ${currency}.';
	@override String atmNotDispensable({required Object notes}) => 'Il bancomat non può erogare questo importo. Usa una combinazione di banconote: ${notes}.';
	@override String atmOverBankLimit({required Object bank, required Object limit, required Object currency}) => '${bank} eroga al massimo ${limit} ${currency} per prelievo.';
}

// Path: coordinator.bolt12
class _Translations$coordinator$bolt12$it extends Translations$coordinator$bolt12$en {
	_Translations$coordinator$bolt12$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Supporto BOLT12';
	@override String get body => 'Questo coordinatore può pagare i portafogli che ricevono pagamenti tramite offerte BOLT12. Puoi usare questi portafogli per i pagamenti ai taker o i rimborsi ai maker.';
	@override String get details => 'Un’offerta BOLT12 è una richiesta di pagamento Lightning riutilizzabile che puoi condividere come testo o codice QR. La stessa offerta può ricevere più pagamenti, quindi non devi creare e condividere una nuova richiesta ogni volta. Il tuo portafoglio di ricezione deve supportare le offerte BOLT12.';
	@override String get learnMore => 'Scopri di più su bolt12.org';
}

// Path: coordinator.info
class _Translations$coordinator$info$it extends Translations$coordinator$info$en {
	_Translations$coordinator$info$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get fee => 'commissione';
	@override String rangeDisplay({required Object minAmount, required Object maxAmount, required Object currency}) => 'Importo: ${minAmount}-${maxAmount} ${currency}';
	@override String feeDisplay({required Object fee}) => '${fee}% commissione';
}

// Path: coordinator.selector
class _Translations$coordinator$selector$it extends Translations$coordinator$selector$en {
	_Translations$coordinator$selector$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get loading => 'Caricamento Coordinatori...';
	@override String get errorLoading => 'Errore nel Caricamento Coordinatori';
	@override String get choose => 'Scegli Coordinatore';
	@override String get viewNostrProfile => 'Visualizza profilo Nostr';
	@override String get unresponsive => 'Questo coordinatore non risponde';
	@override String get waitingResponse => 'In attesa della risposta del coordinatore';
	@override String get termsAccept => 'Accetto i ';
	@override String get termsOfUsage => 'Termini di utilizzo';
}

// Path: coordinator.dialog
class _Translations$coordinator$dialog$it extends Translations$coordinator$dialog$en {
	_Translations$coordinator$dialog$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get makerFee => 'Commissione Maker';
	@override String get takerFee => 'Commissione Taker';
	@override String get amountRange => 'Range Importo';
	@override String get reservationTime => 'Tempo di Prenotazione';
	@override String get currencies => 'Valute';
	@override String get viewTerms => 'Visualizza Termini';
}

// Path: coordinator.details
class _Translations$coordinator$details$it extends Translations$coordinator$details$en {
	_Translations$coordinator$details$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Coordinatore';
	@override String get relaysInUse => 'Relay in uso';
	@override String get relaysInUseHint => 'Tutta la comunicazione con questo coordinatore passa per questi relay (dalla sua lista NIP-65).';
	@override String get noRelays => 'Nessun relay ancora noto';
	@override String get makerFee => 'Commissione maker';
	@override String get takerFee => 'Commissione taker';
	@override String get amountRange => 'Intervallo importo';
	@override String get maxPremium => 'Premio max';
	@override String get maxPremiumInfoTitle => 'Premio';
	@override String get maxPremiumInfoBody => 'Il premio è un sovrapprezzo opzionale rispetto al tasso di mercato che un maker può impostare su un\'offerta. Con un premio, il maker blocca meno satoshi per lo stesso importo in fiat, quindi il taker paga sopra il mercato e il maker trattiene la differenza. Questo valore è il premio massimo che questo coordinatore consente sulle sue offerte.';
	@override String get premiumRange => 'Intervallo del premio';
	@override String get premiumRangeInfoBody => 'In questo intervallo un maker può impostare un premio (prezzo sopra il mercato) o uno sconto (prezzo sotto il mercato). Con uno sconto, il maker blocca più satoshi per lo stesso importo in fiat, quindi il taker riceve più satoshi rispetto al tasso di mercato. Con un premio, blocca meno satoshi e trattiene la differenza.';
	@override String get reservationTime => 'Tempo di prenotazione';
	@override String get currencies => 'Valute';
	@override String get paymentSystem => 'Sistema di pagamento';
	@override String get version => 'Versione';
	@override String get yourOffers => 'Le tue offerte';
	@override String get successfulOffers => 'Offerte riuscite (30g)';
	@override String get statusOnline => 'Online';
	@override String get statusOffline => 'Offline';
	@override String get statusUnknown => 'Sconosciuto';
	@override String get openNostrProfile => 'Apri profilo Nostr';
	@override String get termsOfUsage => 'Termini di utilizzo';
}

// Path: coordinator.coldStart
class _Translations$coordinator$coldStart$it extends Translations$coordinator$coldStart$en {
	_Translations$coordinator$coldStart$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Scoperta dei coordinatori';
	@override String body({required Object app}) => '${app} sta trovando coordinatori pubblici, controllando quali sono raggiungibili e abilitando per te un piccolo set predefinito.';
	@override String get settingsHint => 'Puoi cambiare i coordinatori abilitati più tardi nelle Impostazioni.';
	@override String get ok => 'OK';
	@override String get discovered => 'Scoperti';
	@override String get candidates => 'Candidati';
	@override String get enabled => 'Abilitati';
	@override String get recordsTitle => 'Coordinatori attuali';
	@override String get recordEnabled => 'Abilitato';
	@override String get recordHealthyCandidate => 'Candidato raggiungibile';
	@override String get recordOfflineCandidate => 'Candidato offline';
	@override String get recordChecking => 'Controllo';
	@override String get recordDiscovered => 'Scoperto';
	@override late final _Translations$coordinator$coldStart$phases$it phases = _Translations$coordinator$coldStart$phases$it._(_root);
}

// Path: coordinator.management
class _Translations$coordinator$management$it extends Translations$coordinator$management$en {
	_Translations$coordinator$management$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Gestione Coordinatori';
	@override String get availableCoordinators => 'Coordinatori';
	@override String get noCoordinators => 'Nessun coordinatore trovato.';
	@override String get online => 'Online';
	@override String get unknownOffline => 'Sconosciuto/Offline';
	@override String get openNostrProfile => 'Apri Profilo Nostr';
	@override String get enable => 'Abilita';
	@override String get remove => 'Rimuovi';
	@override String get addCustomWhitelist => 'Aggiungi coordinatore personalizzato';
	@override String get addCustomWhitelistHint => 'npub1...';
	@override String get add => 'Aggiungi';
	@override String get coordinatorDisabled => 'Coordinatore disabilitato';
	@override String get coordinatorEnabled => 'Coordinatore abilitato';
	@override String get coordinatorAdded => 'Coordinatore aggiunto alla whitelist personalizzata';
	@override String get coordinatorRemoved => 'Coordinatore rimosso dalla whitelist personalizzata';
	@override String get coordinatorAddInfoUnavailable => 'Nessuna informazione sul coordinatore trovata sui relay. Coordinatore non aggiunto.';
	@override String get pleaseEnterNpub => 'Inserisci un npub';
	@override String get error => 'Errore';
	@override String get metricYourOffers => 'Le tue offerte';
	@override String get metricYourOffersTooltip => 'Numero di offerte che hai completato con successo con questo coordinatore.';
	@override String get metricNetworkOffers => 'Offerte (30g)';
	@override String get metricNetworkOffersTooltip => 'Offerte risolte con successo da questo coordinatore tra tutti gli utenti negli ultimi 30 giorni.';
}

// Path: disputeChat.evidenceDeadline
class _Translations$disputeChat$evidenceDeadline$it extends Translations$disputeChat$evidenceDeadline$en {
	_Translations$disputeChat$evidenceDeadline$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Scadenza per l’invio delle prove';
	@override String remaining({required Object time}) => 'Fornisci le prove a sostegno della tua posizione entro ${time}. Dopo la scadenza, il coordinatore può decidere a favore della controparte in base alle prove disponibili.';
	@override String get expired => 'Il periodo per le prove è terminato. Il coordinatore può ora decidere in base alle prove disponibili.';
	@override String period({required Object time}) => 'Il coordinatore concede fino a ${time} per le prove dopo l’apertura della disputa. Il conto alla rovescia inizierà quando sarà disponibile l’orario della disputa.';
}

// Path: disputeChat.tooltips
class _Translations$disputeChat$tooltips$it extends Translations$disputeChat$tooltips$en {
	_Translations$disputeChat$tooltips$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get refresh => 'Aggiorna messaggi';
	@override String get attachEvidence => 'Allega prova di pagamento';
	@override String get send => 'Invia messaggio';
}

// Path: disputeChat.errors
class _Translations$disputeChat$errors$it extends Translations$disputeChat$errors$en {
	_Translations$disputeChat$errors$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get accountNotReady => 'La messaggistica privata sarà disponibile quando il tuo account Nostr sarà pronto.';
	@override String get subscriptionFailed => 'Connessione ai messaggi privati non riuscita. Aggiorna la conversazione.';
	@override String get decryptFailed => 'Non è stato possibile decifrare un messaggio privato.';
	@override String get operationFailed => 'L’operazione di messaggistica privata non è riuscita. Riprova.';
	@override String get nostrNotInitialized => 'Nostr non è inizializzato.';
	@override String get attachmentsRequireNip17 => 'Gli allegati sono disponibili solo nel canale NIP-17.';
}

// Path: receivingInvoice.errors
class _Translations$receivingInvoice$errors$it extends Translations$receivingInvoice$errors$en {
	_Translations$receivingInvoice$errors$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get walletUnavailable => 'Il servizio wallet non è disponibile.';
	@override String get noBolt11 => 'Il wallet non ha restituito una fattura BOLT11.';
}

// Path: maker.refundInvoice
class _Translations$maker$refundInvoice$it extends Translations$maker$refundInvoice$en {
	_Translations$maker$refundInvoice$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Il coordinatore ha deciso a tuo favore';
	@override String instructions({required Object amount}) => 'Scegli un wallet di ricezione o incolla una fattura Lightning di esattamente ${amount} per il rimborso.';
	@override String get invoiceLabel => 'Fattura di rimborso con importo esatto';
	@override String get submit => 'Invia fattura di rimborso';
	@override String get addWallet => 'Aggiungi un nuovo wallet';
	@override String get noReceivingWallet => 'Non è configurato alcun wallet di ricezione. Aggiungine uno o incolla una fattura da un altro wallet.';
	@override String get paymentFailed => 'Il precedente tentativo di rimborso non è riuscito. Scegli un altro wallet o invia una nuova fattura.';
	@override String submitFailed({required Object details}) => 'Impossibile inviare la fattura di rimborso: ${details}';
	@override late final _Translations$maker$refundInvoice$errors$it errors = _Translations$maker$refundInvoice$errors$it._(_root);
}

// Path: maker.roleSelection
class _Translations$maker$roleSelection$it extends Translations$maker$roleSelection$en {
	_Translations$maker$roleSelection$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get button => 'PAGA con Lightning';
}

// Path: maker.amountForm
class _Translations$maker$amountForm$it extends Translations$maker$amountForm$en {
	_Translations$maker$amountForm$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override late final _Translations$maker$amountForm$progress$it progress = _Translations$maker$amountForm$progress$it._(_root);
	@override late final _Translations$maker$amountForm$labels$it labels = _Translations$maker$amountForm$labels$it._(_root);
	@override late final _Translations$maker$amountForm$actions$it actions = _Translations$maker$amountForm$actions$it._(_root);
	@override late final _Translations$maker$amountForm$bank$it bank = _Translations$maker$amountForm$bank$it._(_root);
	@override late final _Translations$maker$amountForm$twintScan$it twintScan = _Translations$maker$amountForm$twintScan$it._(_root);
	@override late final _Translations$maker$amountForm$tooltips$it tooltips = _Translations$maker$amountForm$tooltips$it._(_root);
	@override late final _Translations$maker$amountForm$category$it category = _Translations$maker$amountForm$category$it._(_root);
	@override late final _Translations$maker$amountForm$onboarding$it onboarding = _Translations$maker$amountForm$onboarding$it._(_root);
	@override late final _Translations$maker$amountForm$errors$it errors = _Translations$maker$amountForm$errors$it._(_root);
}

// Path: maker.payInvoice
class _Translations$maker$payInvoice$it extends Translations$maker$payInvoice$en {
	_Translations$maker$payInvoice$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Paga questa fattura Hold:';
	@override late final _Translations$maker$payInvoice$actions$it actions = _Translations$maker$payInvoice$actions$it._(_root);
	@override late final _Translations$maker$payInvoice$feedback$it feedback = _Translations$maker$payInvoice$feedback$it._(_root);
	@override late final _Translations$maker$payInvoice$errors$it errors = _Translations$maker$payInvoice$errors$it._(_root);
}

// Path: maker.waitTaker
class _Translations$maker$waitTaker$it extends Translations$maker$waitTaker$en {
	_Translations$maker$waitTaker$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get message => 'In attesa che un Taker riservi la tua offerta...';
	@override String progressLabel({required Object time}) => 'In attesa del taker: ${time}';
	@override String get errorActiveOfferDetailsLost => 'Errore: Dettagli dell\'offerta attiva persi.';
	@override String errorFailedToRetrieveBlik({required Object code}) => 'Errore: Impossibile recuperare il codice ${code}.';
	@override String errorRetrievingBlik({required Object code, required Object details}) => 'Errore nel recupero del codice ${code}: ${details}';
	@override String offerNoLongerAvailable({required Object status}) => 'L\'offerta non è più disponibile (Stato: ${status}).';
	@override String get errorCouldNotIdentifyOffer => 'Errore: Impossibile identificare l\'offerta da annullare.';
	@override String offerCannotBeCancelled({required Object status}) => 'L\'offerta non può essere annullata nello stato attuale (${status}).';
	@override String get offerCancelledSuccessfully => 'Offerta annullata con successo.';
	@override String failedToCancelOffer({required Object details}) => 'Impossibile annullare l\'offerta: ${details}';
	@override String get offerExpiredTitle => 'Offerta scaduta';
	@override String get offerExpiredMessage => 'Nessun taker ha riservato la tua offerta in tempo.';
	@override String get recreateOffer => 'Nuova offerta — stesso importo';
}

// Path: maker.waitForBlik
class _Translations$maker$waitForBlik$it extends Translations$maker$waitForBlik$en {
	_Translations$maker$waitForBlik$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String title({required Object code}) => 'In attesa di ${code}';
	@override String get messageInfo => 'Il Taker ha riservato l\'offerta!';
	@override String messageWaiting({required Object code}) => 'In attesa del codice ${code}...';
	@override String progressLabel({required Object seconds}) => 'Riservata: ${seconds} s rimanenti';
}

// Path: maker.confirmPayment
class _Translations$maker$confirmPayment$it extends Translations$maker$confirmPayment$en {
	_Translations$maker$confirmPayment$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String title({required Object code}) => 'Codice ${code} ricevuto!';
	@override String retrieving({required Object code}) => 'Recupero codice ${code}...';
	@override String get instructions => 'Inserisci questo codice nel terminale di pagamento. Quando il Taker conferma nella sua app bancaria e il pagamento va a buon fine, premi Conferma qui sotto.';
	@override String instruction1({required Object code}) => 'Inserisci il codice nella richiesta di pagamento ${code}.';
	@override String get instruction2 => 'Attendi che il Taker confermi il pagamento nella sua app.';
	@override String get instruction3 => 'Quando il pagamento va a buon fine, premi Conferma qui sotto:';
	@override String mbwayAtmInstructions({required Object amount, required Object minutes}) => 'Per prelevare ${amount} €, recati al MULTIBANCO più vicino, premi il tasto verde e scegli l\'opzione "Levantar Dinheiro" (Preleva contante). Inserisci il codice. Questo codice è valido per ${minutes} minuti.';
	@override String takerChargedWarning({required Object code}) => 'Il taker ha segnalato che il pagamento ${code} è stato addebitato sul suo conto bancario. Se lo contrassegni come non valido, si creerà un conflitto.';
	@override String autoConfirmInfo({required Object code}) => 'A meno che tu non contrassegni il ${code} come non valido, il pagamento sarà confermato automaticamente e il taker pagato allo scadere di questo timer.';
	@override String autoConfirmCountdown({required Object time}) => 'Conferma automatica tra ${time}';
	@override String expiredTitle({required Object code}) => 'Codice ${code} Scaduto';
	@override String expiredWarning({required Object code}) => 'Il codice ${code} è scaduto. Devi confermare manualmente lo stato del pagamento:';
	@override String expiredInstruction1({required Object code}) => 'Se il pagamento ${code} è andato a buon fine e hai completato l\'acquisto, clicca "Conferma pagamento riuscito" qui sotto.';
	@override String expiredInstruction2({required Object code}) => 'Se il pagamento ${code} è fallito o non è stato completato, clicca "Codice ${code} Non Valido" qui sotto.';
	@override late final _Translations$maker$confirmPayment$actions$it actions = _Translations$maker$confirmPayment$actions$it._(_root);
	@override late final _Translations$maker$confirmPayment$confirmDialog$it confirmDialog = _Translations$maker$confirmPayment$confirmDialog$it._(_root);
	@override late final _Translations$maker$confirmPayment$invalidBlikDisputeDialog$it invalidBlikDisputeDialog = _Translations$maker$confirmPayment$invalidBlikDisputeDialog$it._(_root);
	@override late final _Translations$maker$confirmPayment$feedback$it feedback = _Translations$maker$confirmPayment$feedback$it._(_root);
	@override late final _Translations$maker$confirmPayment$errors$it errors = _Translations$maker$confirmPayment$errors$it._(_root);
}

// Path: maker.invalidBlik
class _Translations$maker$invalidBlik$it extends Translations$maker$invalidBlik$en {
	_Translations$maker$invalidBlik$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String title({required Object code}) => 'Codice ${code} Non Valido';
	@override String info({required Object code}) => 'Hai contrassegnato il codice ${code} come non valido. In attesa che il taker fornisca un nuovo codice o avvii una disputa.';
}

// Path: maker.conflict
class _Translations$maker$conflict$it extends Translations$maker$conflict$en {
	_Translations$maker$conflict$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Conflitto Offerta';
	@override String get headline => 'Conflitto Offerta Segnalato';
	@override String body({required Object code}) => 'Hai contrassegnato il codice ${code} come non valido, ma il Taker ha segnalato un conflitto, indicando che ritiene il pagamento andato a buon fine.';
	@override String get instructions => 'Conferma l\'esito prima che scada il timer. Se il pagamento è riuscito, confermalo affinché il Taker possa essere pagato. Se non è riuscito, apri una disputa. Se non fai nulla, verrà aperta automaticamente una disputa formale.';
	@override String timeoutLabel({required Object time}) => 'La disputa formale si aprirà automaticamente tra ${time}';
	@override late final _Translations$maker$conflict$actions$it actions = _Translations$maker$conflict$actions$it._(_root);
	@override late final _Translations$maker$conflict$disputeDialog$it disputeDialog = _Translations$maker$conflict$disputeDialog$it._(_root);
	@override late final _Translations$maker$conflict$feedback$it feedback = _Translations$maker$conflict$feedback$it._(_root);
	@override late final _Translations$maker$conflict$errors$it errors = _Translations$maker$conflict$errors$it._(_root);
	@override late final _Translations$maker$conflict$nostrContact$it nostrContact = _Translations$maker$conflict$nostrContact$it._(_root);
}

// Path: maker.success
class _Translations$maker$success$it extends Translations$maker$success$en {
	_Translations$maker$success$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Offerta completata';
	@override String get headline => 'Pagamento confermato!';
	@override String get subtitle => 'Il Taker verrà ora pagato.';
	@override String get detailsTitle => 'Dettagli offerta:';
	@override String duration({required Object time}) => 'L\'offerta ha richiesto ${time}!';
}

// Path: taker.waitConfirmation
class _Translations$taker$waitConfirmation$it extends Translations$taker$waitConfirmation$en {
	_Translations$taker$waitConfirmation$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override late final _Translations$taker$waitConfirmation$expiredActions$it expiredActions = _Translations$taker$waitConfirmation$expiredActions$it._(_root);
	@override late final _Translations$taker$waitConfirmation$feedback$it feedback = _Translations$taker$waitConfirmation$feedback$it._(_root);
	@override late final _Translations$taker$waitConfirmation$errors$it errors = _Translations$taker$waitConfirmation$errors$it._(_root);
}

// Path: taker.roleSelection
class _Translations$taker$roleSelection$it extends Translations$taker$roleSelection$en {
	_Translations$taker$roleSelection$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String button({required Object code}) => 'VENDI codice ${code} per satoshi';
}

// Path: taker.progress
class _Translations$taker$progress$it extends Translations$taker$progress$en {
	_Translations$taker$progress$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String step1({required Object code}) => 'Invia ${code}';
	@override String step2({required Object code}) => 'Conferma ${code}';
	@override String get step3 => 'Ricevi Pagamento';
}

// Path: taker.submitBlik
class _Translations$taker$submitBlik$it extends Translations$taker$submitBlik$en {
	_Translations$taker$submitBlik$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String generateInBank({required Object bank}) => 'Genera il codice di prelievo nell\'app ${bank}.';
	@override String title({required Object code, required Object digits}) => 'Inserisci ${code} a ${digits} cifre';
	@override String label({required Object code}) => 'Codice ${code}';
	@override String instruction({required Object code}) => 'Inserisci ${code} prima che scada il tempo...';
	@override String timeLimit({required Object code, required Object seconds}) => 'Inserisci ${code} entro: ${seconds} s';
	@override String timeExpired({required Object code}) => 'Il tempo per inserire il codice ${code} è scaduto.';
	@override late final _Translations$taker$submitBlik$actions$it actions = _Translations$taker$submitBlik$actions$it._(_root);
	@override late final _Translations$taker$submitBlik$feedback$it feedback = _Translations$taker$submitBlik$feedback$it._(_root);
	@override late final _Translations$taker$submitBlik$validation$it validation = _Translations$taker$submitBlik$validation$it._(_root);
	@override late final _Translations$taker$submitBlik$errors$it errors = _Translations$taker$submitBlik$errors$it._(_root);
	@override late final _Translations$taker$submitBlik$details$it details = _Translations$taker$submitBlik$details$it._(_root);
}

// Path: taker.criticalCodeDecision
class _Translations$taker$criticalCodeDecision$it extends Translations$taker$criticalCodeDecision$en {
	_Translations$taker$criticalCodeDecision$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Decisione critica';
	@override String explanation({required Object code}) => 'Hai già condiviso un codice ${code} con il maker. Continuando potresti sostituire quel codice, terminare la prenotazione e riaprire l\'offerta ad altri taker.';
	@override String get warningTitle => 'PUOI PERDERE I TUOI FONDI';
	@override String warningBody({required Object code}) => 'Se la banca ha addebitato il pagamento ${code}, NON continuare. Il maker potrebbe aver usato il tuo codice e, dopo questa azione, il coordinatore potrebbe non essere più in grado di garantire il pagamento dei tuoi bitcoin.';
	@override late final _Translations$taker$criticalCodeDecision$actions$it actions = _Translations$taker$criticalCodeDecision$actions$it._(_root);
}

// Path: taker.conflict
class _Translations$taker$conflict$it extends Translations$taker$conflict$en {
	_Translations$taker$conflict$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Conferma del pagamento in attesa';
	@override String get headline => 'In attesa della conferma del Maker';
	@override String body({required Object code}) => 'Hai segnalato che il pagamento ${code} è stato addebitato, ma il Maker ha dichiarato che non è riuscito. Le due segnalazioni sono in conflitto.';
	@override String get instructions => 'Il Maker deve ora confermare l\'esito. Se conferma che il pagamento è riuscito, il tuo pagamento proseguirà. Se conferma che non è riuscito, o se il timer scade, l\'offerta passerà a una disputa formale e la chat della disputa diventerà disponibile.';
	@override String timeoutLabel({required Object time}) => 'La disputa formale si aprirà automaticamente tra ${time}';
	@override late final _Translations$taker$conflict$actions$it actions = _Translations$taker$conflict$actions$it._(_root);
	@override late final _Translations$taker$conflict$feedback$it feedback = _Translations$taker$conflict$feedback$it._(_root);
	@override late final _Translations$taker$conflict$errors$it errors = _Translations$taker$conflict$errors$it._(_root);
}

// Path: taker.dispute
class _Translations$taker$dispute$it extends Translations$taker$dispute$en {
	_Translations$taker$dispute$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get headline => 'Disputa formale aperta';
	@override String get body => 'L\'offerta è ora in fase di revisione da parte del coordinatore. Usa la chat della disputa qui sotto per comunicare con il coordinatore e fornire le prove richieste.';
}

// Path: twint.shop
class _Translations$twint$shop$it extends Translations$twint$shop$en {
	_Translations$twint$shop$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get scanTitle => 'Scansiona il QR del negozio';
	@override String get scanInstructions => 'Scansiona il codice QR di pagamento sul terminale del negozio. L’importo in CHF verrà letto dal codice.';
	@override String get invalidQr => 'Questo codice QR non è un pagamento in negozio in CHF supportato. Scansiona il codice QR di pagamento sul terminale.';
	@override String get amountMismatch => 'Questo codice QR ha un importo diverso. Richiedi un nuovo codice QR con l’importo originale del pagamento.';
	@override String get cameraFailed => 'Fotocamera non disponibile. Consenti l’accesso alla fotocamera nelle impostazioni del dispositivo o del browser, poi riprova.';
	@override String get importImage => 'Importa immagine QR';
	@override String get imageFailed => 'Impossibile leggere un QR di negozio CHF supportato da questa immagine. Scegli un’altra immagine.';
	@override String get scanned => 'QR del negozio scansionato. Controlla l’importo in CHF prima di finanziare l’offerta.';
	@override String get rescan => 'Scansiona un altro codice QR';
	@override String get coordinatorUnsupported => 'Questo coordinatore non supporta i pagamenti QR in negozio. Scegli un coordinatore che li supporti.';
	@override String get loadingFailed => 'Impossibile caricare il codice QR di pagamento. Riprova.';
	@override String get replacementInstructions => 'Scansiona un nuovo codice QR del negozio con lo stesso importo in CHF dell’offerta finanziata.';
	@override String get replacementScanned => 'Il QR sostitutivo corrisponde all’importo finanziato.';
	@override String get qrLabel => 'Codice QR di pagamento TWINT';
	@override String get payInstructions => 'Scansiona questo codice QR con TWINT oppure salva l’immagine e importala dalla tua galleria in TWINT. Controlla l’esercente e l’importo prima di pagare.';
	@override String get saveImage => 'Salva il QR nelle foto';
	@override String get downloadImage => 'Scarica l’immagine QR';
	@override String get saving => 'Salvataggio dell’immagine QR…';
	@override String get saved => 'Immagine QR salvata. Apri TWINT e importala dalla tua galleria.';
	@override String get downloadStarted => 'Download dell’immagine QR avviato. Salvala nelle tue foto per importarla in TWINT.';
	@override String get saveFailed => 'Impossibile salvare l’immagine QR. Controlla le autorizzazioni per le foto e lo spazio di archiviazione disponibile, poi riprova.';
	@override String get expired => 'Questo codice QR è scaduto. Non pagarlo e non usare un’immagine salvata in precedenza.';
}

// Path: twint.scanner
class _Translations$twint$scanner$it extends Translations$twint$scanner$en {
	_Translations$twint$scanner$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String title({required Object code}) => 'Scansiona codice ${code}';
	@override String get importImage => 'Importa schermata';
	@override late final _Translations$twint$scanner$status$it status = _Translations$twint$scanner$status$it._(_root);
}

// Path: twint.flow
class _Translations$twint$flow$it extends Translations$twint$flow$en {
	_Translations$twint$flow$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override late final _Translations$twint$flow$progress$it progress = _Translations$twint$flow$progress$it._(_root);
	@override late final _Translations$twint$flow$takerProgress$it takerProgress = _Translations$twint$flow$takerProgress$it._(_root);
	@override late final _Translations$twint$flow$makerWait$it makerWait = _Translations$twint$flow$makerWait$it._(_root);
	@override late final _Translations$twint$flow$makerExpired$it makerExpired = _Translations$twint$flow$makerExpired$it._(_root);
	@override late final _Translations$twint$flow$makerVerify$it makerVerify = _Translations$twint$flow$makerVerify$it._(_root);
	@override late final _Translations$twint$flow$makerRecode$it makerRecode = _Translations$twint$flow$makerRecode$it._(_root);
	@override late final _Translations$twint$flow$takerPay$it takerPay = _Translations$twint$flow$takerPay$it._(_root);
	@override late final _Translations$twint$flow$takerWait$it takerWait = _Translations$twint$flow$takerWait$it._(_root);
	@override late final _Translations$twint$flow$takerExpired$it takerExpired = _Translations$twint$flow$takerExpired$it._(_root);
}

// Path: twint.waitConfirmation
class _Translations$twint$waitConfirmation$it extends Translations$twint$waitConfirmation$en {
	_Translations$twint$waitConfirmation$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'In attesa del Maker';
	@override String statusLabel({required Object status}) => 'Stato offerta: ${status}';
	@override String waitingMaker({required Object seconds}) => 'In attesa della conferma del Maker: ${seconds} s';
	@override String waitingMakerConfirmation({required Object code, required Object seconds}) => 'In attesa che il Maker confermi che il ${code} è corretto. Tempo rimanente: ${seconds}s';
	@override String importantNotice({required Object code, required Object amount, required Object currency}) => 'MOLTO IMPORTANTE: Assicurati di accettare solo la conferma ${code} per ${amount} ${currency}';
	@override String importantBlikAmountConfirmation({required Object code, required Object amount, required Object currency}) => 'MOLTO IMPORTANTE: Nella tua app bancaria, assicurati di confermare un pagamento ${code} per esattamente ${amount} ${currency}.';
	@override String instructions({required Object minutes, required Object code}) => 'Il maker deve ora inserirlo nel terminale di pagamento entro ${minutes} minuti. Dovrai poi accettare il codice ${code} nella tua app bancaria.';
	@override String instructionsNoConfirm({required Object code, required Object minutes}) => 'Il maker deve ora inserire il tuo codice ${code} allo sportello ATM entro ${minutes} minuti.';
	@override late final _Translations$twint$waitConfirmation$categoryReminder$it categoryReminder = _Translations$twint$waitConfirmation$categoryReminder$it._(_root);
	@override String waitingForMakerToReceive({required Object code}) => 'In attesa che il maker riceva il tuo codice ${code}...';
	@override String makerReceivedBlik({required Object code}) => 'Il maker ha ricevuto il tuo codice ${code}.';
	@override String timerExpiredMessage({required Object code, required Object minutes}) => 'Il tempo di scadenza ${code} di ${minutes} minuti è passato. In attesa che il maker confermi o contrassegni il codice come non valido.';
	@override String timerExpiredActions({required Object code, required Object minutes}) => 'Il tempo di scadenza ${code} di ${minutes} minuti è passato ma il maker non ha ricevuto il codice ${code}. Puoi rinviare un nuovo codice ${code} o annullare.';
	@override String resendBlikButton({required Object code}) => 'Rinvia Nuovo Codice ${code}';
	@override String get navigatedHome => 'Tornato alla home.';
	@override String expiredTitle({required Object code}) => 'Codice ${code} Scaduto';
	@override String expiredWarning({required Object code}) => 'Il maker non ha ricevuto il codice ${code} quindi non ha potuto utilizzarlo.';
	@override String get expiredRelistCountdownLabel => 'La prenotazione termina tra';
	@override String get expiredSentWarning => 'Il maker non ha ancora confermato il pagamento. Cosa vuoi fare?';
	@override String expiredInstruction1({required Object code}) => 'Se vuoi riprovare con un nuovo codice ${code}, rinnova la prenotazione.';
	@override String get expiredInstruction2 => 'Se non vuoi più completare questa transazione, annulla la prenotazione.';
	@override String expiredInstruction3({required Object code}) => 'Se il pagamento ${code} è stato addebitato sul tuo conto bancario, non preoccuparti, i bitcoin sono ancora al sicuro presso il coordinatore.';
	@override late final _Translations$twint$waitConfirmation$takerCharged$it takerCharged = _Translations$twint$waitConfirmation$takerCharged$it._(_root);
	@override late final _Translations$twint$waitConfirmation$expiredActions$it expiredActions = _Translations$twint$waitConfirmation$expiredActions$it._(_root);
	@override late final _Translations$twint$waitConfirmation$feedback$it feedback = _Translations$twint$waitConfirmation$feedback$it._(_root);
	@override late final _Translations$twint$waitConfirmation$errors$it errors = _Translations$twint$waitConfirmation$errors$it._(_root);
}

// Path: twint.paymentProcess
class _Translations$twint$paymentProcess$it extends Translations$twint$paymentProcess$en {
	_Translations$twint$paymentProcess$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Processo di Pagamento';
	@override String get waitingForOfferUpdate => 'In attesa dell\'aggiornamento dello stato dell\'offerta...';
	@override late final _Translations$twint$paymentProcess$states$it states = _Translations$twint$paymentProcess$states$it._(_root);
	@override late final _Translations$twint$paymentProcess$steps$it steps = _Translations$twint$paymentProcess$steps$it._(_root);
	@override late final _Translations$twint$paymentProcess$errors$it errors = _Translations$twint$paymentProcess$errors$it._(_root);
	@override late final _Translations$twint$paymentProcess$loading$it loading = _Translations$twint$paymentProcess$loading$it._(_root);
	@override late final _Translations$twint$paymentProcess$actions$it actions = _Translations$twint$paymentProcess$actions$it._(_root);
}

// Path: twint.paymentFailed
class _Translations$twint$paymentFailed$it extends Translations$twint$paymentFailed$en {
	_Translations$twint$paymentFailed$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Pagamento Fallito';
	@override String instructions({required Object netAmount}) => 'Fornisci una nuova fattura Lightning per ${netAmount}';
	@override late final _Translations$twint$paymentFailed$form$it form = _Translations$twint$paymentFailed$form$it._(_root);
	@override late final _Translations$twint$paymentFailed$actions$it actions = _Translations$twint$paymentFailed$actions$it._(_root);
	@override late final _Translations$twint$paymentFailed$errors$it errors = _Translations$twint$paymentFailed$errors$it._(_root);
	@override late final _Translations$twint$paymentFailed$walletSection$it walletSection = _Translations$twint$paymentFailed$walletSection$it._(_root);
	@override late final _Translations$twint$paymentFailed$loading$it loading = _Translations$twint$paymentFailed$loading$it._(_root);
	@override late final _Translations$twint$paymentFailed$success$it success = _Translations$twint$paymentFailed$success$it._(_root);
}

// Path: twint.paymentSuccess
class _Translations$twint$paymentSuccess$it extends Translations$twint$paymentSuccess$en {
	_Translations$twint$paymentSuccess$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Pagamento Riuscito';
	@override String get message => 'Il tuo pagamento è stato elaborato con successo.';
	@override late final _Translations$twint$paymentSuccess$actions$it actions = _Translations$twint$paymentSuccess$actions$it._(_root);
}

// Path: twint.invalidBlik
class _Translations$twint$invalidBlik$it extends Translations$twint$invalidBlik$en {
	_Translations$twint$invalidBlik$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String title({required Object code}) => 'Codice ${code} Non Valido';
	@override String message({required Object code}) => 'Il Maker ha Rifiutato il Codice ${code}';
	@override String explanation({required Object code}) => 'Il maker dell\'offerta ha indicato che il codice ${code} fornito non era valido o non ha funzionato.\n\nCosa vuoi fare?';
	@override String get werentCharged => 'Se NON ti è stato addebitato:';
	@override String get wereCharged => 'Se ti è stato addebitato:';
	@override late final _Translations$twint$invalidBlik$actions$it actions = _Translations$twint$invalidBlik$actions$it._(_root);
	@override late final _Translations$twint$invalidBlik$confirmDialog$it confirmDialog = _Translations$twint$invalidBlik$confirmDialog$it._(_root);
	@override late final _Translations$twint$invalidBlik$disputeConfirmDialog$it disputeConfirmDialog = _Translations$twint$invalidBlik$disputeConfirmDialog$it._(_root);
	@override late final _Translations$twint$invalidBlik$feedback$it feedback = _Translations$twint$invalidBlik$feedback$it._(_root);
	@override late final _Translations$twint$invalidBlik$errors$it errors = _Translations$twint$invalidBlik$errors$it._(_root);
}

// Path: twint.conflict
class _Translations$twint$conflict$it extends Translations$twint$conflict$en {
	_Translations$twint$conflict$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Conflitto Offerta';
	@override String get headline => 'Conflitto Offerta Segnalato';
	@override String body({required Object code}) => 'Il Maker ha contrassegnato il codice ${code} come non valido, ma tu hai segnalato un conflitto, indicando che ritieni il pagamento andato a buon fine.';
	@override String get instructions => 'Attendi che il coordinatore esamini la situazione. Potrebbero esserti richiesti ulteriori dettagli. Controlla più tardi o contatta l\'assistenza se necessario.';
	@override late final _Translations$twint$conflict$actions$it actions = _Translations$twint$conflict$actions$it._(_root);
	@override late final _Translations$twint$conflict$feedback$it feedback = _Translations$twint$conflict$feedback$it._(_root);
	@override late final _Translations$twint$conflict$errors$it errors = _Translations$twint$conflict$errors$it._(_root);
	@override late final _Translations$twint$conflict$nostrContact$it nostrContact = _Translations$twint$conflict$nostrContact$it._(_root);
}

// Path: blik.instructions
class _Translations$blik$instructions$it extends Translations$blik$instructions$en {
	_Translations$blik$instructions$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String taker({required Object code}) => 'Una volta che il Maker inserisce il codice ${code}, dovrai confermare il pagamento nella tua app bancaria. Assicurati che l\'importo sia corretto prima di confermare.';
}

// Path: home.notifications
class _Translations$home$notifications$it extends Translations$home$notifications$en {
	_Translations$home$notifications$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Ricevi notifiche sulle nuove offerte tramite:';
	@override String get telegram => 'Telegram';
	@override String get simplex => 'SimpleX';
	@override String get matrix => 'Matrix';
	@override String get signal => 'Signal';
	@override String get channelAllBanks => '(tutte le banche)';
	@override String get channelForBankPrefix => '(solo offerte per ';
	@override String get channelForBankSuffix => ')';
	@override String get scopeAllBanks => 'Tutte le banche';
	@override String scopeBankOnly({required Object bank}) => 'Solo ${bank}';
}

// Path: home.statistics
class _Translations$home$statistics$it extends Translations$home$statistics$en {
	_Translations$home$statistics$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Offerte Completate';
	@override String lifetimeCompact({required Object count, required Object code, required Object avgBlikTime, required Object avgPaidTime}) => 'Totale: ${count} transazioni\nAttesa media per ${code}: ${avgBlikTime}\nTempo medio completamento: ${avgPaidTime}';
	@override String last7DaysCompact({required Object count, required Object code, required Object avgBlikTime, required Object avgPaidTime}) => 'Ultimi 7g: ${count} transazioni\nAttesa media per ${code}: ${avgBlikTime}\nTempo medio completamento: ${avgPaidTime}';
	@override String last7DaysSingleLine({required Object count, required Object avgReservationTime, required Object avgPaidTime}) => 'Ultimi 7g: ${count} offerte  |  Media prenot.: ${avgReservationTime}  |  Media Pagato: ${avgPaidTime}';
	@override late final _Translations$home$statistics$errors$it errors = _Translations$home$statistics$errors$it._(_root);
}

// Path: generateNewKey.buttons
class _Translations$generateNewKey$buttons$it extends Translations$generateNewKey$buttons$en {
	_Translations$generateNewKey$buttons$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get generate => 'Genera';
}

// Path: generateNewKey.errors
class _Translations$generateNewKey$errors$it extends Translations$generateNewKey$errors$en {
	_Translations$generateNewKey$errors$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get activeOffer => 'Non puoi generare un nuovo Neko mentre hai un\'offerta attiva.';
	@override String get failed => 'Impossibile generare un nuovo Neko';
}

// Path: generateNewKey.feedback
class _Translations$generateNewKey$feedback$it extends Translations$generateNewKey$feedback$en {
	_Translations$generateNewKey$feedback$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get success => 'Nuovo Neko generato con successo!';
}

// Path: generateNewKey.tooltips
class _Translations$generateNewKey$tooltips$it extends Translations$generateNewKey$tooltips$en {
	_Translations$generateNewKey$tooltips$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get generate => 'Genera Nuovo Neko';
}

// Path: backup.feedback
class _Translations$backup$feedback$it extends Translations$backup$feedback$en {
	_Translations$backup$feedback$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get copied => 'Chiave privata copiata negli appunti!';
}

// Path: backup.tooltips
class _Translations$backup$tooltips$it extends Translations$backup$tooltips$en {
	_Translations$backup$tooltips$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get backup => 'Backup Neko';
}

// Path: restore.labels
class _Translations$restore$labels$it extends Translations$restore$labels$en {
	_Translations$restore$labels$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get privateKey => 'Chiave Privata';
}

// Path: restore.buttons
class _Translations$restore$buttons$it extends Translations$restore$buttons$en {
	_Translations$restore$buttons$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get restore => 'Ripristina';
}

// Path: restore.errors
class _Translations$restore$errors$it extends Translations$restore$errors$en {
	_Translations$restore$errors$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get invalidKey => 'Deve essere una stringa esadecimale di 64 caratteri.';
	@override String get failed => 'Ripristino fallito';
}

// Path: restore.feedback
class _Translations$restore$feedback$it extends Translations$restore$feedback$en {
	_Translations$restore$feedback$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get success => 'Neko ripristinato con successo! L\'app verrà riavviata.';
}

// Path: restore.tooltips
class _Translations$restore$tooltips$it extends Translations$restore$tooltips$en {
	_Translations$restore$tooltips$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get restore => 'Ripristina Neko';
}

// Path: system.errors
class _Translations$system$errors$it extends Translations$system$errors$en {
	_Translations$system$errors$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get generic => 'Si è verificato un errore imprevisto. Riprova.';
	@override String get loadingTimeoutConfig => 'Errore nel caricamento della configurazione timeout.';
	@override String get loadingCoordinatorConfig => 'Errore nel caricamento della configurazione del coordinatore. Riprova.';
	@override String get noPublicKey => 'La tua chiave pubblica non è disponibile. Impossibile procedere.';
	@override String get internalOfferIncomplete => 'Errore interno: I dettagli dell\'offerta sono incompleti. Riprova.';
	@override String get loadingPublicKey => 'Errore nel caricamento della tua chiave pubblica. Riavvia l\'app.';
}

// Path: system.blik
class _Translations$system$blik$it extends Translations$system$blik$en {
	_Translations$system$blik$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String copied({required Object code}) => 'Codice ${code} copiato negli appunti';
}

// Path: myOffers.filter
class _Translations$myOffers$filter$it extends Translations$myOffers$filter$en {
	_Translations$myOffers$filter$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get all => 'Tutte';
	@override String get active => 'Attive';
	@override String get completed => 'Completate';
	@override String get failed => 'Fallite';
}

// Path: myOffers.details
class _Translations$myOffers$details$it extends Translations$myOffers$details$en {
	_Translations$myOffers$details$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Dettagli offerta';
	@override String get notFound => 'Offerta non trovata.';
	@override String get amount => 'Importo';
	@override String get fees => 'Commissioni';
	@override String get sats => 'Satoshi';
	@override String get maker => 'Maker';
	@override String get taker => 'Taker';
	@override String get yourFee => 'La tua commissione';
	@override String get makerFee => 'Commissione maker';
	@override String get takerFee => 'Commissione taker';
	@override String get coordinator => 'Coordinatore';
	@override String get createdAt => 'Creata';
	@override String get reservedAt => 'Prenotata';
	@override String blikReceivedAt({required Object code}) => '${code} inviato';
	@override String get makerConfirmedAt => 'Confermata';
	@override String get settledAt => 'Liquidata';
	@override String get takerPaidAt => 'Taker pagato';
	@override String get id => 'ID offerta';
	@override String get paymentHash => 'Hash pagamento';
	@override String get holdInvoice => 'Hold Invoice';
	@override String get continueActiveOffer => 'Continua offerta attiva';
	@override String after({required Object duration}) => 'dopo ${duration}';
}

// Path: landing.actions
class _Translations$landing$actions$it extends Translations$landing$actions$en {
	_Translations$landing$actions$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String payBlik({required Object code}) => 'Paga ${code}';
	@override String get payBlikSubtitle => 'con bitcoin';
	@override String get sellBlik => 'Compra bitcoin';
	@override String sellBlikSubtitle({required Object code}) => 'con ${code}';
	@override String get howItWorks => 'Come funziona?';
}

// Path: settings.coordinatorConsole
class _Translations$settings$coordinatorConsole$it extends Translations$settings$coordinatorConsole$en {
	_Translations$settings$coordinatorConsole$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Console del coordinatore';
	@override String get subtitle => 'Gestisci le dispute con un firmatario coordinatore';
	@override String get signInTitle => 'Accedi come coordinatore';
	@override String get signInDescription => 'Usa la chiave Nostr che identifica il coordinatore per esaminare e risolvere le dispute.';
	@override String get separateIdentityNote => 'Il firmatario del coordinatore usa una sessione NDK separata e non sostituisce mai l\'identità di trading Neko.';
	@override String get loginWithSignerApp => 'Accedi con l\'app di firma';
	@override String get loginWithExtension => 'Accedi con l\'estensione del browser';
	@override String get loginWithNsec => 'Accedi con nsec';
	@override String get nsecDialogTitle => 'Chiave privata del coordinatore';
	@override String get nsecFieldLabel => 'Chiave privata';
	@override String get nsecSecurityNote => 'La chiave privata viene archiviata in modo sicuro su questo dispositivo ed è usata solo dalla sessione separata del coordinatore.';
	@override String get unsupportedPlatform => 'L\'accesso del coordinatore è attualmente disponibile su Android, Linux e web.';
	@override String get loginFailed => 'Accesso del coordinatore non riuscito';
	@override String get accountsTitle => 'Account coordinatore';
	@override String get savedAccounts => 'Account coordinatore salvati';
	@override String get addAccount => 'Aggiungi account coordinatore';
	@override String get removeAccount => 'Rimuovi account coordinatore';
}

// Path: settings.offerCreation
class _Translations$settings$offerCreation$it extends Translations$settings$offerCreation$en {
	_Translations$settings$offerCreation$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Creazione offerte';
	@override String get defaultCategory => 'Categoria predefinita';
	@override String get defaultBank => 'Banca predefinita';
	@override String get defaultBankNone => 'Nessuna (scegli per offerta)';
	@override String get preferredCoordinator => 'Coordinatore preferito';
	@override String get automaticCoordinator => 'Più affidabile';
	@override String get automaticCoordinatorDescription => 'Sceglie il coordinatore con la migliore reputazione, combinando le tue offerte completate e l\'attività complessiva della rete.';
	@override String get cheapestCoordinator => 'Più economico';
	@override String get cheapestCoordinatorDescription => 'Sceglie il coordinatore disponibile con la commissione del venditore più bassa per ogni offerta.';
	@override String get enablePremium => 'Abilita premio di prezzo';
	@override String get enablePremiumDescription => 'Mostra il cursore del premio durante la creazione delle offerte maker.';
	@override String get defaultPremium => 'Premio predefinito';
	@override String get defaultDiscount => 'Sconto predefinito';
	@override String get defaultPremiumDisabled => 'Abilita il premio di prezzo per impostare un premio predefinito.';
	@override String get premiumPerCoordinatorNote => 'Ogni coordinatore imposta il proprio premio massimo, quindi il tuo valore predefinito è limitato dal coordinatore usato per un\'offerta.';
	@override late final _Translations$settings$offerCreation$categoryOptions$it categoryOptions = _Translations$settings$offerCreation$categoryOptions$it._(_root);
	@override late final _Translations$settings$offerCreation$dialogs$it dialogs = _Translations$settings$offerCreation$dialogs$it._(_root);
}

// Path: settings.display
class _Translations$settings$display$it extends Translations$settings$display$en {
	_Translations$settings$display$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Aspetto';
	@override String get bitcoinUnit => 'Unità bitcoin';
	@override String get bitcoinUnitDescription => 'Scegli come mostrare gli importi bitcoin in tutta l\'app.';
	@override late final _Translations$settings$display$unitOptions$it unitOptions = _Translations$settings$display$unitOptions$it._(_root);
}

// Path: settings.paymentSystem
class _Translations$settings$paymentSystem$it extends Translations$settings$paymentSystem$en {
	_Translations$settings$paymentSystem$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Paese / Sistema di pagamento';
	@override String get subtitle => 'Scegli il sistema di pagamento del tuo paese.';
	@override String get dialogTitle => 'Seleziona il sistema di pagamento';
	@override late final _Translations$settings$paymentSystem$countries$it countries = _Translations$settings$paymentSystem$countries$it._(_root);
}

// Path: notificationSettings.newOfferAlerts
class _Translations$notificationSettings$newOfferAlerts$it extends Translations$notificationSettings$newOfferAlerts$en {
	_Translations$notificationSettings$newOfferAlerts$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get label => 'Avvisi nuove offerte';
	@override String description({required Object app}) => 'Se abilitato, ${app} ti notificherà delle nuove offerte disponibili da accettare dai tuoi coordinatori abilitati mentre l\'app è in background. Potrebbe essere più veloce dei messenger esterni.';
}

// Path: notificationSettings.activeOfferAlerts
class _Translations$notificationSettings$activeOfferAlerts$it extends Translations$notificationSettings$activeOfferAlerts$en {
	_Translations$notificationSettings$activeOfferAlerts$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get label => 'Avvisi offerta attiva';
	@override String description({required Object app}) => 'Se abilitato, ${app} ti avviserà quando lo stato della tua offerta attiva cambia. Il servizio in background resta attivo solo finché hai un\'offerta attiva.';
}

// Path: wallet.details
class _Translations$wallet$details$it extends Translations$wallet$details$en {
	_Translations$wallet$details$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Dettagli del portafoglio';
	@override String get pendingTitle => 'Transazioni in sospeso';
	@override String get finishedTitle => 'Transazioni completate';
}

// Path: wallet.missingReceiving
class _Translations$wallet$missingReceiving$it extends Translations$wallet$missingReceiving$en {
	_Translations$wallet$missingReceiving$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Portafoglio di ricezione richiesto';
	@override String get message => 'Nessun portafoglio configurato per ricevere. Aggiungine uno nelle impostazioni Portafoglio per accettare offerte.';
	@override String get openSettings => 'Impostazioni portafoglio';
}

// Path: wallet.incompatibleReceiving
class _Translations$wallet$incompatibleReceiving$it extends Translations$wallet$incompatibleReceiving$en {
	_Translations$wallet$incompatibleReceiving$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Serve un portafoglio BOLT11';
	@override String get message => 'Questo coordinatore può pagare questa offerta solo tramite BOLT11.';
	@override String get explanation => 'Il tuo portafoglio di ricezione supporta le offerte BOLT12, ma non può creare la fattura BOLT11 richiesta. Aggiungi un portafoglio di ricezione compatibile con BOLT11.';
}

// Path: nwc.labels
class _Translations$nwc$labels$it extends Translations$nwc$labels$en {
	_Translations$nwc$labels$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get connectionString => 'Stringa di Connessione NWC';
	@override String get hint => 'nostr+walletconnect://...';
	@override String get status => 'Stato Connessione';
	@override String get connected => 'Connesso';
	@override String get disconnected => 'Disconnesso';
	@override String get scanQrCode => 'Scansiona il codice QR con la tua connessione NWC';
	@override String get balance => 'Saldo';
	@override String get budget => 'Budget';
	@override String get usedBudget => 'Usato';
	@override String get totalBudget => 'Totale';
	@override String get renewsIn => 'Si rinnova tra';
	@override String get renewalPeriod => 'Periodo di Rinnovo';
	@override String get relay => 'Relay';
	@override String get relays => 'Relay';
}

// Path: nwc.prompts
class _Translations$nwc$prompts$it extends Translations$nwc$prompts$en {
	_Translations$nwc$prompts$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get enter => 'Inserisci la tua stringa di connessione NWC';
	@override String get connect => 'Connetti Portafoglio';
	@override String get disconnect => 'Disconnetti';
	@override String get confirmDisconnect => 'Sei sicuro di voler disconnettere il tuo portafoglio NWC?';
	@override String get pasteConnection => 'Incolla stringa di connessione';
	@override String get chooseMethod => 'Scegli come connettere il tuo portafoglio Lightning';
	@override String get howToGet => 'Non hai ancora una connessione NWC? Scopri come ottenerla!';
	@override String get learnMore => 'Scopri di più su NWC';
}

// Path: nwc.actions
class _Translations$nwc$actions$it extends Translations$nwc$actions$en {
	_Translations$nwc$actions$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get connectAlbyGo => 'Connetti con Alby Go';
	@override String get connectNwc => 'Scansiona QR Code NWC';
}

// Path: nwc.feedback
class _Translations$nwc$feedback$it extends Translations$nwc$feedback$en {
	_Translations$nwc$feedback$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get connected => 'Portafoglio NWC connesso con successo!';
	@override String get disconnected => 'Portafoglio NWC disconnesso';
	@override String get connecting => 'Connessione al portafoglio NWC...';
	@override String get loadingWalletInfo => 'Caricamento informazioni portafoglio...';
}

// Path: nwc.errors
class _Translations$nwc$errors$it extends Translations$nwc$errors$en {
	_Translations$nwc$errors$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String connecting({required Object details}) => 'Errore nella connessione a NWC: ${details}';
	@override String disconnecting({required Object details}) => 'Errore nella disconnessione da NWC: ${details}';
	@override String get invalid => 'Stringa di connessione NWC non valida';
	@override String get required => 'La stringa di connessione NWC è obbligatoria';
	@override String get loadingBalance => 'Impossibile caricare il saldo del portafoglio';
	@override String get loadingBudget => 'Impossibile caricare il budget del portafoglio';
}

// Path: nwc.time
class _Translations$nwc$time$it extends Translations$nwc$time$en {
	_Translations$nwc$time$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String minutes({required Object count}) => '${count}m';
	@override String hours({required Object count}) => '${count}h';
	@override String days({required Object count}) => '${count}g';
	@override String get justNow => 'adesso';
}

// Path: relays.status
class _Translations$relays$status$it extends Translations$relays$status$en {
	_Translations$relays$status$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get connected => 'Connesso';
	@override String get connecting => 'Connessione';
	@override String get reconnecting => 'Riconnessione';
	@override String get disconnected => 'Disconnesso';
}

// Path: relays.popup
class _Translations$relays$popup$it extends Translations$relays$popup$en {
	_Translations$relays$popup$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String title({required Object connected, required Object total}) => 'Relay (${connected}/${total} connessi)';
	@override String get connectingMessage => 'Connessione ai relay...';
}

// Path: offerNotifications.activeService
class _Translations$offerNotifications$activeService$it extends Translations$offerNotifications$activeService$en {
	_Translations$offerNotifications$activeService$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'In attesa di nuove offerte';
	@override String body({required Object app}) => 'Servizio in background che monitora gli eventi Nostr delle offerte ${app}.';
}

// Path: offerNotifications.activeOfferService
class _Translations$offerNotifications$activeOfferService$it extends Translations$offerNotifications$activeOfferService$en {
	_Translations$offerNotifications$activeOfferService$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String title({required Object amount}) => 'Monitoraggio offerta attiva · ${amount}';
	@override String get body => 'Servizio Nostr monitora aggiornamenti';
}

// Path: offerNotifications.funded
class _Translations$offerNotifications$funded$it extends Translations$offerNotifications$funded$en {
	_Translations$offerNotifications$funded$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Offerta finanziata';
	@override String get body => 'La tua fattura hold è stata accettata. L\'offerta è ora attiva.';
}

// Path: offerNotifications.reserved
class _Translations$offerNotifications$reserved$it extends Translations$offerNotifications$reserved$en {
	_Translations$offerNotifications$reserved$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Offerta prenotata';
	@override String get body => 'Un taker ha prenotato la tua offerta.';
}

// Path: offerNotifications.blikReady
class _Translations$offerNotifications$blikReady$it extends Translations$offerNotifications$blikReady$en {
	_Translations$offerNotifications$blikReady$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String title({required Object code}) => 'Codice ${code} pronto';
	@override String body({required Object code}) => 'Il tuo codice ${code} è pronto per essere visualizzato.';
}

// Path: offerNotifications.newOffer
class _Translations$offerNotifications$newOffer$it extends Translations$offerNotifications$newOffer$en {
	_Translations$offerNotifications$newOffer$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Nuova offerta disponibile';
	@override String body({required Object amount, required Object currency, required Object sats}) => '${amount} ${currency} · ${sats}';
	@override String premiumSuffix({required Object percent}) => '+${percent}% premio';
	@override String discountSuffix({required Object percent}) => '-${percent}% sconto';
}

// Path: offerNotifications.categories
class _Translations$offerNotifications$categories$it extends Translations$offerNotifications$categories$en {
	_Translations$offerNotifications$categories$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get shop => 'Negozio';
	@override String get atm => 'ATM';
	@override String get online => 'Online';
}

// Path: offerNotifications.blikPendingReminder
class _Translations$offerNotifications$blikPendingReminder$it extends Translations$offerNotifications$blikPendingReminder$en {
	_Translations$offerNotifications$blikPendingReminder$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String title({required Object code}) => '${code} in attesa di azione';
	@override String body({required Object code}) => 'Conferma il pagamento o segna il codice ${code} come non valido.';
}

// Path: offerNotifications.takerCharged
class _Translations$offerNotifications$takerCharged$it extends Translations$offerNotifications$takerCharged$en {
	_Translations$offerNotifications$takerCharged$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String title({required Object code}) => '${code} addebitato';
	@override String body({required Object code}) => 'Il taker segnala che il ${code} è stato addebitato. Conferma o segna come non valido.';
}

// Path: offerNotifications.invalidBlik
class _Translations$offerNotifications$invalidBlik$it extends Translations$offerNotifications$invalidBlik$en {
	_Translations$offerNotifications$invalidBlik$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String title({required Object code}) => '${code} non valido';
	@override String body({required Object code}) => 'Il maker ha contrassegnato il tuo codice ${code} come non valido.';
}

// Path: offerNotifications.takerPaid
class _Translations$offerNotifications$takerPaid$it extends Translations$offerNotifications$takerPaid$en {
	_Translations$offerNotifications$takerPaid$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Pagamento ricevuto';
	@override String get body => 'Il tuo pagamento Lightning è stato inviato.';
}

// Path: takerBond.result
class _Translations$takerBond$result$it extends Translations$takerBond$result$en {
	_Translations$takerBond$result$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Cauzione';
	@override String get held => 'bloccata';
	@override String get heldInfo => 'Ti viene restituita dopo uno scambio riuscito.';
	@override String get returning => 'in restituzione';
	@override String get returningInfo => 'Sta tornando da te.';
	@override String get returned => 'restituita';
	@override String get returnedInfo => 'È di nuovo tua. Alcuni portafogli impiegano un momento a mostrarla.';
	@override String get dispute => 'in controversia';
	@override String get disputeInfo => 'Il coordinatore la trattiene fino alla decisione sulla controversia.';
	@override String get inReview => 'in verifica';
	@override String get inReviewInfo => 'Il coordinatore sta decidendo se restituirtela.';
	@override String get kept => 'trattenuta';
	@override String get keptInfo => 'Il coordinatore l\'ha trattenuta perché hai annullato, è scaduto il tempo o hai perso una controversia.';
	@override String get keptReviewableInfo => 'Il coordinatore l\'ha trattenuta perché hai annullato o è scaduto il tempo. Se non è stata colpa tua, puoi chiedere una verifica.';
	@override String get keptAfterReviewInfo => 'Il coordinatore l\'ha trattenuta anche dopo una verifica.';
	@override String get askReview => 'Chiedi una verifica';
}

// Path: offers.details.categories
class _Translations$offers$details$categories$it extends Translations$offers$details$categories$en {
	_Translations$offers$details$categories$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get physicalShop => 'Negozio, caffè o ristorante';
	@override String get atmCashout => 'Prelievo contanti da ATM';
	@override String get onlineService => 'Prodotto o servizio online';
}

// Path: offers.details.consents
class _Translations$offers$details$consents$it extends Translations$offers$details$consents$en {
	_Translations$offers$details$consents$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get atm => 'Alcuni ATM aggiungono una commissione extra oltre all\'importo dell\'offerta. Accettando questa offerta, accetti qualsiasi costo bancario aggiuntivo richiesto dall\'ATM.';
	@override String ecommerce({required Object code}) => 'Per vari motivi — come articolo esaurito, correzione di un sovrapprezzo o altri problemi lato commerciante — il commerciante online potrebbe automaticamente restituire denaro sul conto bancario collegato al ${code} che hai generato. Quei fondi arrivano sul tuo conto e non ti appartengono. Se succede, contatta il coordinatore in buona fede e organizza la restituzione dei fondi al maker. Accettando questa offerta, accetti questi termini e giuri solennemente di agire onestamente in tali situazioni.';
}

// Path: coordinator.coldStart.phases
class _Translations$coordinator$coldStart$phases$it extends Translations$coordinator$coldStart$phases$en {
	_Translations$coordinator$coldStart$phases$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get loadingMuteList => 'Caricamento filtri coordinatori';
	@override String get discovering => 'Scoperta coordinatori su Nostr';
	@override String get loadingProfiles => 'Caricamento profili coordinatori';
	@override String get loadingStats => 'Lettura cronologia coordinatori';
	@override String get checkingHealth => 'Controllo stato coordinatori';
	@override String get finalizing => 'Abilitazione coordinatori predefiniti';
	@override String get completed => 'Fatto';
}

// Path: maker.refundInvoice.errors
class _Translations$maker$refundInvoice$errors$it extends Translations$maker$refundInvoice$errors$en {
	_Translations$maker$refundInvoice$errors$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get backendUnavailable => 'Il servizio di pagamento Lightning non è disponibile.';
	@override String get missing => 'Inserisci una fattura di rimborso.';
	@override String get invalid => 'Inserisci una fattura di rimborso BOLT11 valida.';
	@override String get wrongNetwork => 'La fattura di rimborso appartiene alla rete Lightning errata.';
	@override String get wrongAmount => 'La fattura di rimborso deve contenere l’importo esatto del rimborso.';
	@override String get invalidExpiry => 'La fattura di rimborso ha una scadenza non valida.';
	@override String get futureTimestamp => 'La data della fattura di rimborso è nel futuro.';
	@override String get expired => 'La fattura di rimborso è scaduta. Generane una nuova.';
	@override String get invalidPaymentHash => 'La fattura di rimborso non contiene un hash di pagamento valido.';
	@override String get reusedInvoice => 'Usa una nuova fattura; la fattura dell’offerta non può ricevere il rimborso.';
	@override String get unsupportedNetwork => 'Questa rete Lightning non è supportata.';
	@override String get unknown => 'Controlla la fattura e riprova.';
}

// Path: maker.amountForm.progress
class _Translations$maker$amountForm$progress$it extends Translations$maker$amountForm$progress$en {
	_Translations$maker$amountForm$progress$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get step1 => '1. Crea Offerta';
	@override String get step2 => '2. Attendi Taker';
	@override String step3({required Object code}) => '3. Usa ${code}';
}

// Path: maker.amountForm.labels
class _Translations$maker$amountForm$labels$it extends Translations$maker$amountForm$labels$en {
	_Translations$maker$amountForm$labels$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get coordinator => 'Coordinatore';
	@override String get category => 'Categoria';
	@override String get exchangeRate => 'Tasso di Cambio';
	@override String get fee => 'Commissione';
	@override String get satoshisToPay => 'Importo da Pagare';
	@override String get enterAmount => 'Inserisci importo';
	@override String get customAmount => 'Personalizzato';
	@override String get tapToSelect => 'Tocca per selezionare';
	@override String get premium => 'Premio';
	@override String get discount => 'Sconto';
}

// Path: maker.amountForm.actions
class _Translations$maker$amountForm$actions$it extends Translations$maker$amountForm$actions$en {
	_Translations$maker$amountForm$actions$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get generateInvoice => 'Genera Fattura';
}

// Path: maker.amountForm.bank
class _Translations$maker$amountForm$bank$it extends Translations$maker$amountForm$bank$en {
	_Translations$maker$amountForm$bank$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get label => 'Banca';
	@override String get required => 'Scegli una banca';
	@override String shortValidityWarning({required Object minutes}) => 'Il codice di questa banca è valido solo ${minutes} min — vai al bancomat prima di prenotare.';
	@override String get multiHint => 'Seleziona ogni banca con un bancomat vicino a te. L\'offerta va al primo che la accetta da una qualsiasi di esse.';
}

// Path: maker.amountForm.twintScan
class _Translations$maker$amountForm$twintScan$it extends Translations$maker$amountForm$twintScan$en {
	_Translations$maker$amountForm$twintScan$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String cardTitle({required Object code}) => 'Scansiona QR e importo ${code}';
	@override String get cardBody => 'Punta la fotocamera verso la schermata di pagamento. L\'app compilerà automaticamente il codice e, quando visibile, l\'importo.';
	@override String get scanButton => 'Scansiona con la fotocamera';
	@override String get manualButton => 'Inserisci manualmente';
	@override String codeLabel({required Object code}) => 'Codice ${code}';
	@override String get rescan => 'Scansiona di nuovo';
	@override String helperFilled({required Object code}) => 'Il taker vedrà questo codice e lo inserirà in ${code}.';
	@override String helperEmpty({required Object digits}) => 'Scansiona per compilare automaticamente, oppure inserisci manualmente il codice di ${digits} cifre.';
}

// Path: maker.amountForm.tooltips
class _Translations$maker$amountForm$tooltips$it extends Translations$maker$amountForm$tooltips$en {
	_Translations$maker$amountForm$tooltips$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String feeInfo({required Object feePercent}) => 'Il coordinatore applica una commissione maker del ${feePercent}%. Questa commissione viene detratta dal tuo pagamento Lightning.';
	@override String get payInfo => 'Questo calcolo si basa sui tassi di cambio recuperati dal client. Il coordinatore calcolerà l\'importo esatto, e l\'importo della fattura sarà quello finale e definitivo da pagare.';
	@override String get premiumInfo => 'Un premio opzionale ti permette di vendere i tuoi sat sopra il prezzo di mercato. Il premio riduce i sat bloccati nella tua fattura hold per lo stesso importo fiat, così il taker paga sopra il mercato e tu trattieni la differenza. Predefinito disattivato (0%). Il premio massimo è impostato dal coordinatore selezionato.';
	@override String get discountInfo => 'Uno sconto opzionale ti permette di vendere i tuoi sat sotto il prezzo di mercato, rendendo la tua offerta più interessante per i taker. Lo sconto aumenta i sat bloccati nella tua fattura hold per lo stesso importo fiat, quindi il taker riceve più sat rispetto al tasso di mercato. Predefinito disattivato (0%). Lo sconto massimo è impostato dal coordinatore selezionato.';
}

// Path: maker.amountForm.category
class _Translations$maker$amountForm$category$it extends Translations$maker$amountForm$category$en {
	_Translations$maker$amountForm$category$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get label => 'Categoria offerta';
	@override String unsupportedForSystem({required Object system}) => '${system} non supporta questa categoria.';
	@override late final _Translations$maker$amountForm$category$options$it options = _Translations$maker$amountForm$category$options$it._(_root);
	@override late final _Translations$maker$amountForm$category$shortLabels$it shortLabels = _Translations$maker$amountForm$category$shortLabels$it._(_root);
	@override String get atmHint => 'I taker vedranno che questa offerta serve per un prelievo ATM e potrebbero evitarla se la loro banca applica commissioni aggiuntive.';
	@override String physicalShopHint({required Object app, required Object code}) => 'Il posto ideale per usare ${app} è una cassa self-service — poiché aspettare che un taker riservi, generi e confermi il codice ${code} potrebbe richiedere un paio di minuti. Funziona benissimo in negozi, caffè e ristoranti. Se ti senti abbastanza coraggioso da far aspettare un cassiere normale (e le persone in coda dietro di te) quei pochi minuti, complimenti.';
	@override String get ecommerceWarningTitle => 'Rischio rimborso negozio online';
	@override String ecommerceWarningBody({required Object code}) => 'Per vari motivi — come articolo esaurito, correzione di un sovrapprezzo o altri problemi lato commerciante — il negozio online potrebbe emettere automaticamente un rimborso sul conto bancario collegato al ${code}, che è il conto del taker. Il coordinatore non può obbligare il taker a restituire quei fondi a te.';
	@override String get ecommerceConfirmation => 'Capisco il rischio di rimborso e aggiungerò una nota all\'ordine per chiedere al commerciante di rimborsare su un conto diverso se necessario.';
	@override String get whyThisIsNeeded => 'perché è necessario?';
}

// Path: maker.amountForm.onboarding
class _Translations$maker$amountForm$onboarding$it extends Translations$maker$amountForm$onboarding$en {
	_Translations$maker$amountForm$onboarding$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get titlePrefix => 'Novità';
	@override String get title => 'Scegli la categoria dell\'offerta';
	@override String get body => 'Prima di generare la fattura, scegli la categoria che descrive meglio ciò che stai pagando.';
	@override String get showWhy => 'Perché è importante?';
	@override String get hideWhy => 'Nascondi dettagli';
	@override String get whyTitle => 'La categoria giusta aiuta i taker a decidere in modo sicuro';
	@override String get whyBody => 'Situazioni diverse comportano aspettative e rischi diversi. I prelievi ATM possono includere commissioni bancarie extra, mentre gli acquisti online possono avere casi particolari sui rimborsi. Selezionare la categoria corretta dà ai taker il contesto necessario prima di accettare la tua offerta.';
	@override String get cta => 'Ho capito';
}

// Path: maker.amountForm.errors
class _Translations$maker$amountForm$errors$it extends Translations$maker$amountForm$errors$en {
	_Translations$maker$amountForm$errors$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String initiating({required Object details}) => 'Errore nell\'avvio dell\'offerta: ${details}';
	@override String get publicKeyNotLoaded => 'Errore: Chiave pubblica non ancora caricata.';
	@override String get noCoordinatorMatchesAmount => 'Nessun coordinatore supporta questo importo. Prova con un valore diverso.';
	@override String get categoryRequired => 'Seleziona una categoria per l\'offerta.';
	@override String get ecommerceConfirmationRequired => 'Conferma il rischio di rimborso del negozio online prima di continuare.';
}

// Path: maker.payInvoice.actions
class _Translations$maker$payInvoice$actions$it extends Translations$maker$payInvoice$actions$en {
	_Translations$maker$payInvoice$actions$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get copy => 'Copia Fattura';
	@override String get payInWallet => 'Apri nel Wallet Esterno';
	@override String get connectWallet => 'Connetti Wallet';
	@override String get payWithNwc => 'Paga';
	@override String get paying => 'Pagamento in corso...';
}

// Path: maker.payInvoice.feedback
class _Translations$maker$payInvoice$feedback$it extends Translations$maker$payInvoice$feedback$en {
	_Translations$maker$payInvoice$feedback$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get copied => 'Fattura copiata negli appunti!';
	@override String get waitingConfirmation => 'In attesa della conferma del pagamento...';
	@override String get nwcConnected => 'Wallet NWC connesso!';
	@override String get nwcPaymentSuccess => 'Pagamento riuscito!';
}

// Path: maker.payInvoice.errors
class _Translations$maker$payInvoice$errors$it extends Translations$maker$payInvoice$errors$en {
	_Translations$maker$payInvoice$errors$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get couldNotOpenApp => 'Impossibile aprire l\'app Lightning per la fattura.';
	@override String openingApp({required Object details}) => 'Errore nell\'apertura dell\'app Lightning: ${details}';
	@override String get publicKeyNotAvailable => 'La chiave pubblica non è disponibile.';
	@override String get couldNotFetchActive => 'Impossibile recuperare i dettagli dell\'offerta attiva. Potrebbe essere scaduta.';
	@override String nwcPaymentFailed({required Object details}) => 'Pagamento fallito: ${details}';
	@override String get nwcNotConnected => 'Wallet NWC non connesso';
	@override String insufficientBalance({required Object required, required Object available}) => 'Saldo insufficiente. Necessari ${required} sats, disponibili ${available} sats';
	@override String get cancelOfferAlreadyFunded => 'Il coordinatore segnala che questa offerta è già finanziata. Non può essere annullata ora.';
	@override String cancelFailed({required Object details}) => 'Impossibile annullare l\'offerta: ${details}';
}

// Path: maker.confirmPayment.actions
class _Translations$maker$confirmPayment$actions$it extends Translations$maker$confirmPayment$actions$en {
	_Translations$maker$confirmPayment$actions$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get confirm => 'Conferma pagamento riuscito';
	@override String markInvalid({required Object code}) => 'Codice ${code} Non Valido';
	@override String copyBlik({required Object code}) => 'Copia ${code}';
}

// Path: maker.confirmPayment.confirmDialog
class _Translations$maker$confirmPayment$confirmDialog$it extends Translations$maker$confirmPayment$confirmDialog$en {
	_Translations$maker$confirmPayment$confirmDialog$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Confermare il Pagamento?';
	@override String content({required Object code}) => 'Questa azione è irreversibile. Dopo la conferma:\n\n• Il Taker riceverà i fondi immediatamente\n• Il coordinatore non potrà contestare i fondi\n• Non puoi annullare questa azione\n\nConferma solo se il pagamento ${code} è andato a buon fine.';
	@override String get cancel => 'Annulla';
	@override String get confirmButton => 'Sì, Conferma Pagamento';
}

// Path: maker.confirmPayment.invalidBlikDisputeDialog
class _Translations$maker$confirmPayment$invalidBlikDisputeDialog$it extends Translations$maker$confirmPayment$invalidBlikDisputeDialog$en {
	_Translations$maker$confirmPayment$invalidBlikDisputeDialog$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Aprire una Disputa?';
	@override String content({required Object code}) => 'Il taker ha segnalato che il pagamento ${code} è stato addebitato sul suo conto.\n\nContrassegnarlo come non valido aprirà immediatamente una DISPUTA che richiede l\'intervento del coordinatore.\n\n• Potrebbe essere addebitata una commissione per disputa se il verdetto sarà contro di te\n• La fattura hold verrà saldata immediatamente\n• Sarà necessaria una verifica manuale\n\nProcedi solo se sei certo che il pagamento ${code} NON è andato a buon fine.';
	@override String get cancel => 'Annulla';
	@override String get confirmButton => 'Sì, Apri Disputa';
}

// Path: maker.confirmPayment.feedback
class _Translations$maker$confirmPayment$feedback$it extends Translations$maker$confirmPayment$feedback$en {
	_Translations$maker$confirmPayment$feedback$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get confirmed => 'Il Maker ha confermato il pagamento.';
	@override String get confirmedTakerPaid => 'Pagamento confermato! Il Taker riceverà i fondi.';
	@override String progressLabel({required Object seconds}) => 'Conferma in corso: ${seconds} s rimanenti';
}

// Path: maker.confirmPayment.errors
class _Translations$maker$confirmPayment$errors$it extends Translations$maker$confirmPayment$errors$en {
	_Translations$maker$confirmPayment$errors$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String failedToRetrieve({required Object code}) => 'Errore: Impossibile recuperare il codice ${code}.';
	@override String retrieving({required Object code, required Object details}) => 'Errore nel recupero del codice ${code}: ${details}';
	@override String get missingHashOrKey => 'Errore: Hash di pagamento o chiave pubblica mancante.';
	@override String incorrectState({required Object status}) => 'L\'offerta non è nello stato corretto per la conferma (Stato: ${status})';
	@override String confirming({required Object details}) => 'Errore nella conferma del pagamento: ${details}';
	@override String get invalidState => 'Errore: Stato dell\'offerta non valido ricevuto.';
	@override String get internalIncomplete => 'Errore interno: Dettagli dell\'offerta incompleti.';
	@override String notAwaitingConfirmation({required Object status}) => 'L\'offerta non è più in attesa di conferma (Stato: ${status}).';
	@override String get unexpectedStatus => 'Stato dell\'offerta inaspettato ricevuto dal server.';
}

// Path: maker.conflict.actions
class _Translations$maker$conflict$actions$it extends Translations$maker$conflict$actions$en {
	_Translations$maker$conflict$actions$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get back => 'Torna alla Home';
	@override String confirmPayment({required Object code}) => 'Ho sbagliato, conferma che il pagamento ${code} è riuscito';
	@override String openDispute({required Object code}) => 'Il pagamento ${code} NON è riuscito, APRI DISPUTA';
	@override String get submitDispute => 'Invia Disputa';
}

// Path: maker.conflict.disputeDialog
class _Translations$maker$conflict$disputeDialog$it extends Translations$maker$conflict$disputeDialog$en {
	_Translations$maker$conflict$disputeDialog$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Aprire una disputa?';
	@override String get content => 'Aprire una disputa richiede una verifica manuale da parte del coordinatore, che richiederà tempo. Una commissione per disputa sarà addebitata se la disputa sarà risolta contro di te. La fattura hold verrà saldata per evitare che scada. Se la disputa sarà risolta a tuo favore, riceverai un rimborso (meno le commissioni) su un portafoglio a tua scelta.';
	@override String get contentDetailed => 'Aprire una disputa richiederà l\'intervento manuale del coordinatore, che richiede tempo e comporta una commissione per disputa.\n\nLa fattura hold verrà saldata immediatamente per evitare che scada prima della risoluzione della disputa.\n\nSe la disputa sarà risolta a tuo favore, l\'importo in satoshi verrà rimborsato su un portafoglio a tua scelta (meno le commissioni). Assicurati di avere un portafoglio pronto per ricevere.';
	@override late final _Translations$maker$conflict$disputeDialog$actions$it actions = _Translations$maker$conflict$disputeDialog$actions$it._(_root);
}

// Path: maker.conflict.feedback
class _Translations$maker$conflict$feedback$it extends Translations$maker$conflict$feedback$en {
	_Translations$maker$conflict$feedback$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get disputeOpenedSuccess => 'Disputa aperta con successo. Il coordinatore esaminerà la situazione.';
}

// Path: maker.conflict.errors
class _Translations$maker$conflict$errors$it extends Translations$maker$conflict$errors$en {
	_Translations$maker$conflict$errors$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String openingDispute({required Object error}) => 'Errore nell\'apertura della disputa: ${error}';
}

// Path: maker.conflict.nostrContact
class _Translations$maker$conflict$nostrContact$it extends Translations$maker$conflict$nostrContact$en {
	_Translations$maker$conflict$nostrContact$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Contatta il Coordinatore su Nostr';
	@override String get description => 'Puoi inviare un DM al coordinatore direttamente per assistenza con questa disputa.';
	@override String get copyNpub => 'Copia npub';
	@override String get openProfile => 'Visualizza Profilo';
	@override String get npubCopied => 'Npub del coordinatore copiato negli appunti!';
	@override String get yourIdentityDescription => 'Per inviare DM, accedi con la tua chiave privata Neko (nsec) in qualsiasi client Nostr che supporta i messaggi diretti.';
	@override String get manageNekoKeys => 'Gestisci Chiavi Neko';
}

// Path: taker.waitConfirmation.expiredActions
class _Translations$taker$waitConfirmation$expiredActions$it extends Translations$taker$waitConfirmation$expiredActions$en {
	_Translations$taker$waitConfirmation$expiredActions$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get checkReportStatus => 'Controlla stato / riprova';
}

// Path: taker.waitConfirmation.feedback
class _Translations$taker$waitConfirmation$feedback$it extends Translations$taker$waitConfirmation$feedback$en {
	_Translations$taker$waitConfirmation$feedback$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get chargeReported => 'Segnalazione di addebito ricevuta. In attesa della risposta del Maker o della conferma automatica.';
}

// Path: taker.waitConfirmation.errors
class _Translations$taker$waitConfirmation$errors$it extends Translations$taker$waitConfirmation$errors$en {
	_Translations$taker$waitConfirmation$errors$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get reportingConflictUnconfirmed => 'Conferma della segnalazione in attesa. La consegna è incerta. Controlla lo stato per riprovare se la segnalazione è ancora necessaria. Se lo stato resta indisponibile, contatta l’assistenza.';
}

// Path: taker.submitBlik.actions
class _Translations$taker$submitBlik$actions$it extends Translations$taker$submitBlik$actions$en {
	_Translations$taker$submitBlik$actions$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String submit({required Object code}) => 'Invia ${code}';
}

// Path: taker.submitBlik.feedback
class _Translations$taker$submitBlik$feedback$it extends Translations$taker$submitBlik$feedback$en {
	_Translations$taker$submitBlik$feedback$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String pasted({required Object code}) => 'Codice ${code} incollato.';
}

// Path: taker.submitBlik.validation
class _Translations$taker$submitBlik$validation$it extends Translations$taker$submitBlik$validation$en {
	_Translations$taker$submitBlik$validation$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String invalidFormat({required Object code, required Object digits}) => 'Inserisci un codice ${code} valido a ${digits} cifre.';
}

// Path: taker.submitBlik.errors
class _Translations$taker$submitBlik$errors$it extends Translations$taker$submitBlik$errors$en {
	_Translations$taker$submitBlik$errors$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String submitting({required Object code, required Object details}) => 'Errore nell\'invio del codice ${code}: ${details}';
	@override String clipboardInvalid({required Object code, required Object digits}) => 'Gli appunti non contengono un codice ${code} valido a ${digits} cifre.';
	@override String get stateChanged => 'Errore: Lo stato dell\'offerta è cambiato.';
	@override String get stateNotValid => 'Errore: Lo stato dell\'offerta non è più valido.';
	@override String fetchedIdMismatch({required Object fetchedId, required Object initialId}) => 'L\'ID dell\'offerta attiva recuperata (${fetchedId}) non corrisponde all\'ID iniziale (${initialId}). Mismatch di stato?';
	@override String get paymentHashMissing => 'Hash di pagamento dell\'offerta mancante dopo il recupero.';
}

// Path: taker.submitBlik.details
class _Translations$taker$submitBlik$details$it extends Translations$taker$submitBlik$details$en {
	_Translations$taker$submitBlik$details$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String requestedAmount({required Object code}) => 'Importo ${code} richiesto';
	@override String get exchangeRate => 'Tasso di Cambio';
	@override String get takerFee => 'Commissione taker';
	@override String get status => 'Stato';
	@override String get youllReceive => 'Riceverai';
}

// Path: taker.criticalCodeDecision.actions
class _Translations$taker$criticalCodeDecision$actions$it extends Translations$taker$criticalCodeDecision$actions$en {
	_Translations$taker$criticalCodeDecision$actions$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get cancel => 'Torna indietro e controlla la banca';
	@override String get proceed => 'NON mi è stato addebitato — continua';
}

// Path: taker.conflict.actions
class _Translations$taker$conflict$actions$it extends Translations$taker$conflict$actions$en {
	_Translations$taker$conflict$actions$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get back => 'Torna alla Home';
}

// Path: taker.conflict.feedback
class _Translations$taker$conflict$feedback$it extends Translations$taker$conflict$feedback$en {
	_Translations$taker$conflict$feedback$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get reported => 'Conflitto di pagamento segnalato. In attesa della conferma del Maker.';
}

// Path: taker.conflict.errors
class _Translations$taker$conflict$errors$it extends Translations$taker$conflict$errors$en {
	_Translations$taker$conflict$errors$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String reporting({required Object details}) => 'Errore nella segnalazione del conflitto: ${details}';
}

// Path: twint.scanner.status
class _Translations$twint$scanner$status$it extends Translations$twint$scanner$status$en {
	_Translations$twint$scanner$status$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String align({required Object code}) => 'Allinea il QR ${code} e il testo dell\'importo all\'interno dell\'inquadratura.';
	@override String notRecognized({required Object code}) => 'Codice ${code} non ancora riconosciuto. Tieni in vista il QR e l\'importo, oppure compila manualmente il modulo.';
	@override String get amountFailed => 'La scansione della fotocamera non è riuscita a estrarre l\'importo. Puoi comunque usare il risultato del QR e correggere i campi manualmente.';
	@override String get imageFailed => 'Impossibile trovare un codice TWINT o importo CHF in questa schermata. Scegli un’altra immagine.';
}

// Path: twint.flow.progress
class _Translations$twint$flow$progress$it extends Translations$twint$flow$progress$en {
	_Translations$twint$flow$progress$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get step1 => '1. Crea offerta';
	@override String get step2 => '2. Attendi taker';
	@override String get step3 => '3. Conferma';
}

// Path: twint.flow.takerProgress
class _Translations$twint$flow$takerProgress$it extends Translations$twint$flow$takerProgress$en {
	_Translations$twint$flow$takerProgress$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String step1({required Object code}) => '1. Paga ${code}';
	@override String get step2 => '2. Ricevi sats';
}

// Path: twint.flow.makerWait
class _Translations$twint$flow$makerWait$it extends Translations$twint$flow$makerWait$en {
	_Translations$twint$flow$makerWait$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get takerPaying => 'Il taker sta pagando';
	@override String yourCode({required Object code}) => 'Il tuo codice ${code}';
	@override String offerExpires({required Object code}) => '${code} scade';
	@override String get autoExpires => 'Scade automaticamente';
	@override String codeExpiresIn({required Object code}) => '${code} scadrà tra...';
	@override String get cancelOffer => 'Annulla offerta';
	@override String reservedInfo({required Object code}) => 'Un taker ha riservato la tua offerta e sta pagando il tuo codice ${code} nella sua app bancaria. Quando il pagamento arriva al tuo esercente, confermalo qui sotto.';
	@override String get confirmReceived => 'Conferma pagamento ricevuto';
	@override late final _Translations$twint$flow$makerWait$confirmDialog$it confirmDialog = _Translations$twint$flow$makerWait$confirmDialog$it._(_root);
}

// Path: twint.flow.makerExpired
class _Translations$twint$flow$makerExpired$it extends Translations$twint$flow$makerExpired$en {
	_Translations$twint$flow$makerExpired$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String title({required Object code}) => '${code} probabilmente scaduto';
	@override String warning({required Object code}) => 'Il codice ${code} è probabilmente scaduto — ma il taker potrebbe comunque essere riuscito a pagarlo. Controlla il tuo esercente: hai il tempo indicato sotto per confermare il pagamento.';
	@override String get timerCaption => 'Tempo per confermare';
	@override String get disputeHint => 'Puoi anche lasciar scadere il timer. Se il taker dichiara di aver pagato, si apre un conflitto/disputa in cui entrambe le parti dovranno fornire prove al coordinatore per risolvere il problema.';
}

// Path: twint.flow.makerVerify
class _Translations$twint$flow$makerVerify$it extends Translations$twint$flow$makerVerify$en {
	_Translations$twint$flow$makerVerify$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Hai ricevuto il pagamento?';
	@override String body({required Object amount, required Object code}) => 'Il taker segnala di aver pagato ${amount} al tuo codice ${code}.';
	@override String get hint => 'Controlla lo stato del pagamento con il tuo esercente (terminale del negozio o transazione online). In caso di dubbi, aspetta e ricontrolla più tardi prima di decidere.';
	@override String get autoConfirms => 'Tempo rimasto per rispondere';
	@override String get confirmReceived => 'Conferma ricezione';
	@override String get openDispute => 'Apri disputa';
}

// Path: twint.flow.makerRecode
class _Translations$twint$flow$makerRecode$it extends Translations$twint$flow$makerRecode$en {
	_Translations$twint$flow$makerRecode$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Offerta scaduta';
	@override String body({required Object code}) => 'Nessun taker ha completato lo scambio. Inserisci un nuovo codice ${code} per ripubblicare questa offerta, oppure annullala.';
	@override String scanCardTitle({required Object code}) => 'Scansiona il nuovo QR ${code}';
	@override String get scanCardBody => 'Punta la fotocamera sulla schermata di pagamento. L\'app precompilerà il nuovo codice — l\'importo resta invariato.';
	@override String fieldLabel({required Object code}) => 'Nuovo codice ${code}';
	@override String get autoCancels => 'Annulla automaticamente';
	@override String get relist => 'Ripubblica con un nuovo codice';
	@override String get cancelOffer => 'Annulla offerta';
}

// Path: twint.flow.takerPay
class _Translations$twint$flow$takerPay$it extends Translations$twint$flow$takerPay$en {
	_Translations$twint$flow$takerPay$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String title({required Object code}) => 'Paga con ${code}';
	@override String body({required Object code, required Object amount}) => 'Apri la tua app ${code} e paga ${amount} usando:';
	@override String get codeExpires => 'Il codice scade';
	@override String get paid => 'Ho pagato';
	@override String get cancel => 'Annulla';
}

// Path: twint.flow.takerWait
class _Translations$twint$flow$takerWait$it extends Translations$twint$flow$takerWait$en {
	_Translations$twint$flow$takerWait$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'In attesa del maker';
	@override String body({required Object code}) => 'Il maker sta verificando se il tuo pagamento ${code} è arrivato al suo esercente. Deve confermare la ricezione o aprire una disputa.';
	@override String get info => 'Se il maker non intraprende alcuna azione prima che il timer scada, il pagamento si conferma automaticamente e riceverai i tuoi sats.';
	@override String get autoConfirms => 'Conferma automatica';
	@override String get makerAnswers => 'Tempo rimasto al maker per rispondere';
	@override String get infoDeposit => 'Se il maker non risponde prima che il timer scada, il coordinatore verifica il pagamento e decide. Conservane uno screenshot.';
}

// Path: twint.flow.takerExpired
class _Translations$twint$flow$takerExpired$it extends Translations$twint$flow$takerExpired$en {
	_Translations$twint$flow$takerExpired$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String title({required Object code}) => '${code} probabilmente scaduto';
	@override String warning({required Object code}) => 'Il codice ${code} è probabilmente scaduto. Ora devi prendere una decisione importante — scegli con attenzione.';
	@override String optionPaid({required Object code}) => 'Se HAI pagato il codice ${code} nella tua app bancaria, segnalo come pagato. Questo ti impegna a tale dichiarazione: il maker dovrà confermare per sbloccare i bitcoin, oppure aprire una disputa in cui entrambe le parti forniranno prove al coordinatore.';
	@override String get optionCancel => 'Se NON hai pagato, annulla la prenotazione. È irreversibile — se il pagamento è in realtà andato a buon fine, il coordinatore non potrà più garantirti i sats.';
	@override String noDecision({required Object code}) => 'Se non prendi alcuna decisione prima della scadenza del timer, il coordinatore presumerà che tu NON abbia pagato il codice ${code}. Il maker potrà quindi annullare l\'offerta — annullando la hold invoice — dopo di che il coordinatore non potrà più liquidarti i sats, anche se hai pagato.';
	@override String get timerCaption => 'Tempo per decidere';
	@override String markPaid({required Object code}) => 'Ho pagato il codice ${code}';
	@override String get cancel => 'Annulla prenotazione';
	@override late final _Translations$twint$flow$takerExpired$markPaidDialog$it markPaidDialog = _Translations$twint$flow$takerExpired$markPaidDialog$it._(_root);
	@override late final _Translations$twint$flow$takerExpired$cancelDialog$it cancelDialog = _Translations$twint$flow$takerExpired$cancelDialog$it._(_root);
}

// Path: twint.waitConfirmation.categoryReminder
class _Translations$twint$waitConfirmation$categoryReminder$it extends Translations$twint$waitConfirmation$categoryReminder$en {
	_Translations$twint$waitConfirmation$categoryReminder$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get atm => 'Promemoria offerta ATM: la tua banca potrebbe ancora chiederti di approvare una commissione ATM extra oltre all\'importo principale.';
	@override String get ecommerce => 'Promemoria ordine online: se il commerciante invia un rimborso automatico al tuo conto bancario, contatta il coordinatore e restituiscilo.';
}

// Path: twint.waitConfirmation.takerCharged
class _Translations$twint$waitConfirmation$takerCharged$it extends Translations$twint$waitConfirmation$takerCharged$en {
	_Translations$twint$waitConfirmation$takerCharged$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String title({required Object code}) => 'Hai segnalato che il ${code} è stato addebitato';
	@override String message({required Object minutes}) => 'Il maker ha ${minutes} minuti per confermare il pagamento o contestarlo. Se non fa nulla, il pagamento verrà confermato automaticamente e riceverai i bitcoin.';
}

// Path: twint.waitConfirmation.expiredActions
class _Translations$twint$waitConfirmation$expiredActions$it extends Translations$twint$waitConfirmation$expiredActions$en {
	_Translations$twint$waitConfirmation$expiredActions$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String reportConflict({required Object code}) => 'Il ${code} è stato addebitato sul mio conto bancario';
	@override String renewReservation({required Object code}) => 'Riprova con un nuovo codice ${code}';
	@override String get cancelReservation => 'Annulla prenotazione';
}

// Path: twint.waitConfirmation.feedback
class _Translations$twint$waitConfirmation$feedback$it extends Translations$twint$waitConfirmation$feedback$en {
	_Translations$twint$waitConfirmation$feedback$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get makerConfirmed => 'Il Maker ha confermato il pagamento.';
	@override String get paymentSuccessful => 'Pagamento riuscito! Riceverai i fondi a breve.';
	@override String get conflictReported => 'Conflitto segnalato. Il coordinatore esaminerà la situazione.';
}

// Path: twint.waitConfirmation.errors
class _Translations$twint$waitConfirmation$errors$it extends Translations$twint$waitConfirmation$errors$en {
	_Translations$twint$waitConfirmation$errors$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get invalidOfferStateReceived => 'Ricevuta un\'offerta con stato non valido per questa schermata. Ripristino in corso.';
	@override String reportingConflict({required Object details}) => 'Errore nella segnalazione del conflitto: ${details}';
}

// Path: twint.paymentProcess.states
class _Translations$twint$paymentProcess$states$it extends Translations$twint$paymentProcess$states$en {
	_Translations$twint$paymentProcess$states$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get preparing => 'Preparazione invio pagamento...';
	@override String get sending => 'Invio pagamento...';
	@override String get received => 'Pagamento ricevuto!';
	@override String get failed => 'Pagamento fallito';
	@override String get waitingUpdate => 'In attesa dell\'aggiornamento dell\'offerta...';
}

// Path: twint.paymentProcess.steps
class _Translations$twint$paymentProcess$steps$it extends Translations$twint$paymentProcess$steps$en {
	_Translations$twint$paymentProcess$steps$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String makerConfirmedBlik({required Object code}) => 'Il Maker ha confermato il pagamento ${code}';
	@override String get makerInvoiceSettled => 'Fattura hold del Maker saldata';
	@override String get takerInvoicePaid => 'Pagamento della tua fattura Lightning';
	@override String get takerPaymentFailed => 'Pagamento alla tua fattura fallito';
}

// Path: twint.paymentProcess.errors
class _Translations$twint$paymentProcess$errors$it extends Translations$twint$paymentProcess$errors$en {
	_Translations$twint$paymentProcess$errors$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String sending({required Object details}) => 'Errore nell\'invio del pagamento: ${details}';
	@override String get notConfirmed => 'Offerta non confermata dal Maker.';
	@override String get expired => 'Offerta scaduta.';
	@override String get cancelled => 'Offerta annullata.';
	@override String get paymentFailed => 'Pagamento dell\'offerta fallito.';
	@override String get unknown => 'Errore offerta sconosciuto.';
	@override String get takerPaymentFailed => 'Il pagamento alla tua fattura Lightning è fallito.';
	@override String get noPublicKey => 'Errore: Impossibile recuperare la tua chiave pubblica.';
	@override String get loadingPublicKey => 'Errore nel caricamento dei tuoi dati';
	@override String get missingPaymentHash => 'Errore: Dettagli di pagamento mancanti.';
}

// Path: twint.paymentProcess.loading
class _Translations$twint$paymentProcess$loading$it extends Translations$twint$paymentProcess$loading$en {
	_Translations$twint$paymentProcess$loading$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get publicKey => 'Caricamento dei tuoi dati...';
}

// Path: twint.paymentProcess.actions
class _Translations$twint$paymentProcess$actions$it extends Translations$twint$paymentProcess$actions$en {
	_Translations$twint$paymentProcess$actions$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get goToFailureDetails => 'Riprova con nuova fattura';
}

// Path: twint.paymentFailed.form
class _Translations$twint$paymentFailed$form$it extends Translations$twint$paymentFailed$form$en {
	_Translations$twint$paymentFailed$form$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get newInvoiceLabel => 'Nuova fattura Lightning';
	@override String get newInvoiceHint => 'Inserisci la tua fattura BOLT11';
}

// Path: twint.paymentFailed.actions
class _Translations$twint$paymentFailed$actions$it extends Translations$twint$paymentFailed$actions$en {
	_Translations$twint$paymentFailed$actions$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get retryPayment => 'Invia Nuova Fattura';
}

// Path: twint.paymentFailed.errors
class _Translations$twint$paymentFailed$errors$it extends Translations$twint$paymentFailed$errors$en {
	_Translations$twint$paymentFailed$errors$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get enterValidInvoice => 'Inserisci una fattura valida';
	@override String updatingInvoice({required Object details}) => 'Errore nell\'aggiornamento della fattura: ${details}';
	@override String get paymentRetryFailed => 'Nuovo tentativo di pagamento fallito. Controlla la fattura o riprova più tardi.';
	@override String get takerPublicKeyNotFound => 'Chiave pubblica del taker non trovata.';
	@override String generateFailed({required Object details}) => 'Impossibile generare la fattura: ${details}';
}

// Path: twint.paymentFailed.walletSection
class _Translations$twint$paymentFailed$walletSection$it extends Translations$twint$paymentFailed$walletSection$en {
	_Translations$twint$paymentFailed$walletSection$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Genera fattura dal portafoglio';
	@override String get defaultLabel => 'predefinito';
	@override String tapToGenerate({required Object amountSats}) => 'Tocca per generare la fattura per ${amountSats}';
}

// Path: twint.paymentFailed.loading
class _Translations$twint$paymentFailed$loading$it extends Translations$twint$paymentFailed$loading$en {
	_Translations$twint$paymentFailed$loading$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get processingPayment => 'Elaborazione del nuovo tentativo di pagamento...';
}

// Path: twint.paymentFailed.success
class _Translations$twint$paymentFailed$success$it extends Translations$twint$paymentFailed$success$en {
	_Translations$twint$paymentFailed$success$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Pagamento Riuscito';
	@override String get message => 'Il tuo pagamento è stato elaborato con successo.';
}

// Path: twint.paymentSuccess.actions
class _Translations$twint$paymentSuccess$actions$it extends Translations$twint$paymentSuccess$actions$en {
	_Translations$twint$paymentSuccess$actions$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get goHome => 'Vai alla home';
}

// Path: twint.invalidBlik.actions
class _Translations$twint$invalidBlik$actions$it extends Translations$twint$invalidBlik$actions$en {
	_Translations$twint$invalidBlik$actions$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String retry({required Object code}) => 'Invia nuovo codice ${code}';
	@override String get cancelReservation => 'Annulla Transazione';
	@override String get reportConflict => 'Avvia Disputa';
	@override String get returnHome => 'Torna alla home';
}

// Path: twint.invalidBlik.confirmDialog
class _Translations$twint$invalidBlik$confirmDialog$it extends Translations$twint$invalidBlik$confirmDialog$en {
	_Translations$twint$invalidBlik$confirmDialog$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Sei sicuro?';
	@override String get content => 'Una volta toccato, non si può tornare indietro.\n\nSe l\'importo è STATO effettivamente addebitato dal tuo conto bancario, il coordinatore NON potrà garantirti la ricezione dei bitcoin e potresti perdere i tuoi fondi.\n\nSe non sei sicuro, è meglio attendere un po\' e verificare di NON essere stato addebitato prima di continuare.';
	@override late final _Translations$twint$invalidBlik$confirmDialog$actions$it actions = _Translations$twint$invalidBlik$confirmDialog$actions$it._(_root);
}

// Path: twint.invalidBlik.disputeConfirmDialog
class _Translations$twint$invalidBlik$disputeConfirmDialog$it extends Translations$twint$invalidBlik$disputeConfirmDialog$en {
	_Translations$twint$invalidBlik$disputeConfirmDialog$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Aprire una disputa?';
	@override String get content => 'Apri una disputa solo se l\'importo È STATO addebitato dal tuo conto bancario.\n\nIl coordinatore esaminerà manualmente il tuo caso, il che richiede tempo. Dovrai fornire una prova di pagamento.';
	@override late final _Translations$twint$invalidBlik$disputeConfirmDialog$actions$it actions = _Translations$twint$invalidBlik$disputeConfirmDialog$actions$it._(_root);
}

// Path: twint.invalidBlik.feedback
class _Translations$twint$invalidBlik$feedback$it extends Translations$twint$invalidBlik$feedback$en {
	_Translations$twint$invalidBlik$feedback$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get conflictReportedSuccess => 'Conflitto segnalato. Il coordinatore lo esaminerà.';
}

// Path: twint.invalidBlik.errors
class _Translations$twint$invalidBlik$errors$it extends Translations$twint$invalidBlik$errors$en {
	_Translations$twint$invalidBlik$errors$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get reservationFailed => 'Impossibile riservare nuovamente l\'offerta';
	@override String conflictReport({required Object details}) => 'Errore nella segnalazione del conflitto: ${details}';
}

// Path: twint.conflict.actions
class _Translations$twint$conflict$actions$it extends Translations$twint$conflict$actions$en {
	_Translations$twint$conflict$actions$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get back => 'Torna alla Home';
}

// Path: twint.conflict.feedback
class _Translations$twint$conflict$feedback$it extends Translations$twint$conflict$feedback$en {
	_Translations$twint$conflict$feedback$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get reported => 'Conflitto segnalato. Il coordinatore esaminerà.';
}

// Path: twint.conflict.errors
class _Translations$twint$conflict$errors$it extends Translations$twint$conflict$errors$en {
	_Translations$twint$conflict$errors$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String reporting({required Object details}) => 'Errore nella segnalazione del conflitto: ${details}';
}

// Path: twint.conflict.nostrContact
class _Translations$twint$conflict$nostrContact$it extends Translations$twint$conflict$nostrContact$en {
	_Translations$twint$conflict$nostrContact$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Contatta il Coordinatore su Nostr';
	@override String get description => 'Puoi inviare un DM al coordinatore direttamente per assistenza con questa disputa.';
	@override String get copyNpub => 'Copia npub';
	@override String get openProfile => 'Visualizza Profilo';
	@override String get npubCopied => 'Npub del coordinatore copiato negli appunti!';
	@override String get yourIdentityDescription => 'Per inviare DM, accedi con la tua chiave privata Neko (nsec) in qualsiasi client Nostr che supporta i messaggi diretti.';
	@override String get manageNekoKeys => 'Gestisci Chiavi Neko';
}

// Path: home.statistics.errors
class _Translations$home$statistics$errors$it extends Translations$home$statistics$errors$en {
	_Translations$home$statistics$errors$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String loading({required Object error}) => 'Errore nel caricamento delle statistiche: ${error}';
}

// Path: settings.offerCreation.categoryOptions
class _Translations$settings$offerCreation$categoryOptions$it extends Translations$settings$offerCreation$categoryOptions$en {
	_Translations$settings$offerCreation$categoryOptions$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get shop => 'Negozio, caffè o ristorante';
	@override String get atm => 'Prelievo ATM';
	@override String get online => 'Servizio/prodotto online';
}

// Path: settings.offerCreation.dialogs
class _Translations$settings$offerCreation$dialogs$it extends Translations$settings$offerCreation$dialogs$en {
	_Translations$settings$offerCreation$dialogs$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get selectCategory => 'Seleziona la categoria predefinita';
	@override String get selectBank => 'Seleziona la banca predefinita';
	@override String get selectCoordinator => 'Seleziona il coordinatore preferito';
	@override String get premiumHint => 'Inserisci una percentuale come 1.5. I valori vengono arrotondati a passi di 0.5%.';
	@override String get premiumHelper => 'Applicato quando il premio di prezzo è abilitato e limitato al massimo del coordinatore selezionato.';
}

// Path: settings.display.unitOptions
class _Translations$settings$display$unitOptions$it extends Translations$settings$display$unitOptions$en {
	_Translations$settings$display$unitOptions$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get sats => 'sat';
	@override String get bitcoin => '₿ (BIP-177)';
}

// Path: settings.paymentSystem.countries
class _Translations$settings$paymentSystem$countries$it extends Translations$settings$paymentSystem$countries$en {
	_Translations$settings$paymentSystem$countries$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get PL => 'Polonia';
	@override String get PT => 'Portogallo';
	@override String get CH => 'Svizzera';
	@override String get SK => 'Slovacchia';
}

// Path: maker.amountForm.category.options
class _Translations$maker$amountForm$category$options$it extends Translations$maker$amountForm$category$options$en {
	_Translations$maker$amountForm$category$options$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get physicalShop => 'Negozio, caffè o ristorante';
	@override String get atmCashout => 'Prelievo contanti da ATM';
	@override String get onlineService => 'Prodotto o servizio online';
}

// Path: maker.amountForm.category.shortLabels
class _Translations$maker$amountForm$category$shortLabels$it extends Translations$maker$amountForm$category$shortLabels$en {
	_Translations$maker$amountForm$category$shortLabels$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get shop => 'Negozio';
	@override String get atm => 'ATM';
	@override String get online => 'Online';
}

// Path: maker.conflict.disputeDialog.actions
class _Translations$maker$conflict$disputeDialog$actions$it extends Translations$maker$conflict$disputeDialog$actions$en {
	_Translations$maker$conflict$disputeDialog$actions$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get confirm => 'Apri Disputa';
	@override String get cancel => 'Annulla';
}

// Path: twint.flow.makerWait.confirmDialog
class _Translations$twint$flow$makerWait$confirmDialog$it extends Translations$twint$flow$makerWait$confirmDialog$en {
	_Translations$twint$flow$makerWait$confirmDialog$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Confermare il pagamento ricevuto?';
	@override String content({required Object code}) => 'Conferma solo se sei ASSOLUTAMENTE sicuro che il pagamento ${code} sia stato ricevuto con successo dal tuo esercente.\n\nLa conferma regola la hold invoice Lightning e invia immediatamente i sats al taker — non può essere annullata.';
	@override String get cancel => 'Annulla';
	@override String get confirmButton => 'Sì, pagamento ricevuto';
}

// Path: twint.flow.takerExpired.markPaidDialog
class _Translations$twint$flow$takerExpired$markPaidDialog$it extends Translations$twint$flow$takerExpired$markPaidDialog$en {
	_Translations$twint$flow$takerExpired$markPaidDialog$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Confermi di aver pagato?';
	@override String content({required Object code}) => 'Continua solo se sei sicuro che il pagamento ${code} sia stato addebitato nella tua app bancaria.\n\nAl maker verrà chiesto di confermare la ricezione per sbloccare i bitcoin. Se la nega, si apre una disputa ed entrambe le parti dovranno fornire prove al coordinatore.';
	@override String get cancel => 'Indietro';
	@override String get confirmButton => 'Sì, ho pagato';
}

// Path: twint.flow.takerExpired.cancelDialog
class _Translations$twint$flow$takerExpired$cancelDialog$it extends Translations$twint$flow$takerExpired$cancelDialog$en {
	_Translations$twint$flow$takerExpired$cancelDialog$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get title => 'Annullare la prenotazione?';
	@override String content({required Object code}) => 'Annulla solo se NON hai pagato il codice ${code}.\n\nNon può essere annullato: se il pagamento è in realtà andato a buon fine, il coordinatore NON potrà garantire che tu riceva i sats.';
	@override String get cancel => 'Indietro';
	@override String get confirmButton => 'Sì, annulla';
}

// Path: twint.invalidBlik.confirmDialog.actions
class _Translations$twint$invalidBlik$confirmDialog$actions$it extends Translations$twint$invalidBlik$confirmDialog$actions$en {
	_Translations$twint$invalidBlik$confirmDialog$actions$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get proceed => 'Sono sicuro, continua';
	@override String get cancel => 'Annulla';
}

// Path: twint.invalidBlik.disputeConfirmDialog.actions
class _Translations$twint$invalidBlik$disputeConfirmDialog$actions$it extends Translations$twint$invalidBlik$disputeConfirmDialog$actions$en {
	_Translations$twint$invalidBlik$disputeConfirmDialog$actions$it._(TranslationsIt root) : this._root = root, super.internal(root);

	final TranslationsIt _root; // ignore: unused_field

	// Translations
	@override String get proceed => 'Sì, sono stato addebitato';
	@override String get cancel => 'Annulla';
}

/// The flat map containing all translations for locale <it>.
/// Only for edge cases! For simple maps, use the map function of this library.
///
/// The Dart AOT compiler has issues with very large switch statements,
/// so the map is split into smaller functions (512 entries each).
extension on TranslationsIt {
	dynamic _flatMapFunction(String path) {
		return switch (path) {
			'app.title' => ({required Object app}) => '${app}',
			'app.greeting' => 'Ciao!',
			'app.changelog' => 'Registro modifiche',
			'theme.switchToLight' => 'Passa al tema chiaro',
			'theme.switchToDark' => 'Passa al tema scuro',
			'theme.openNostr' => 'Apri il profilo Nostr',
			'common.sk_atms' => 'codice ATM',
			'common.code' => 'codice',
			'common.buttons.cancel' => 'Annulla',
			'common.buttons.save' => 'Salva',
			'common.buttons.done' => 'Fatto',
			'common.buttons.retry' => 'Riprova',
			'common.buttons.goHome' => 'Vai alla Home',
			'common.buttons.saveAndContinue' => 'Salva e Continua',
			'common.buttons.reveal' => 'Mostra',
			'common.buttons.hide' => 'Nascondi',
			'common.buttons.copy' => 'Copia',
			'common.buttons.close' => 'Chiudi',
			'common.buttons.restore' => 'Ripristina',
			'common.buttons.faq' => 'FAQ',
			'common.labels.amount' => ({required Object currency}) => 'Importo (${currency})',
			'common.labels.status' => ({required Object status}) => 'Stato: ${status}',
			'common.labels.role' => ({required Object role}) => 'Ruolo: ${role}',
			'common.notifications.success' => 'Successo',
			'common.notifications.error' => 'Errore',
			'common.notifications.loading' => 'Caricamento...',
			'common.clipboard.copyToClipboard' => 'Copia negli appunti',
			'common.clipboard.pasteFromClipboard' => 'Incolla dagli appunti',
			'common.clipboard.copied' => 'Copiato negli appunti!',
			'common.actions.cancelAndReturnToOffers' => 'Annulla e torna alle offerte',
			'common.actions.cancelAndReturnHome' => 'Annulla e torna alla Home',
			'lightningAddress.labels.address' => 'Indirizzo Lightning (LNURL)',
			'lightningAddress.labels.hint' => 'utente@dominio.com',
			'lightningAddress.labels.short' => ({required Object address}) => 'Indirizzo Lightning: ${address}',
			'lightningAddress.labels.receivingAddress' => 'Il tuo indirizzo di ricezione:',
			'lightningAddress.prompts.enter' => 'Inserisci il tuo indirizzo Lightning per continuare',
			'lightningAddress.prompts.edit' => 'Modifica',
			'lightningAddress.prompts.invalid' => 'Inserisci un indirizzo Lightning valido',
			'lightningAddress.prompts.required' => 'L\'indirizzo Lightning è obbligatorio.',
			'lightningAddress.prompts.enterToTakeOffer' => 'Devi impostare un indirizzo Lightning per accettare un\'offerta.',
			'lightningAddress.prompts.missing' => 'Indirizzo Lightning mancante. Aggiungine uno per poter accettare offerte.',
			'lightningAddress.prompts.add' => 'Aggiungi',
			'lightningAddress.prompts.delete' => 'Elimina',
			'lightningAddress.prompts.confirmDelete' => 'Sei sicuro di voler eliminare il tuo indirizzo Lightning?',
			'lightningAddress.prompts.howToGet' => 'Non hai ancora un indirizzo Lightning? Scopri come ottenerne uno!',
			'lightningAddress.prompts.learnMore' => 'Scopri di più sull\'indirizzo Lightning',
			'lightningAddress.feedback.saved' => 'Indirizzo Lightning salvato!',
			'lightningAddress.feedback.updated' => 'Indirizzo Lightning aggiornato!',
			'lightningAddress.feedback.valid' => 'Indirizzo Lightning valido',
			'lightningAddress.errors.saving' => ({required Object details}) => 'Errore nel salvataggio dell\'indirizzo: ${details}',
			'lightningAddress.errors.loading' => ({required Object details}) => 'Errore nel caricamento dell\'indirizzo Lightning: ${details}',
			'nfc.actions.scan' => 'Scansiona NFC',
			'nfc.actions.addWallet' => 'Aggiungi wallet',
			'nfc.prompts.addTitle' => 'Aggiungere il wallet Lightning?',
			'nfc.prompts.addMessage' => ({required Object address}) => 'Trovato questo indirizzo Lightning su un tag NFC: ${address}\n\nVuoi aggiungerlo come wallet LNURL?',
			'nfc.feedback.readyToScan' => 'Avvicina il telefono al tag NFC',
			'nfc.feedback.alreadyScanning' => 'Scansione NFC già in corso',
			'nfc.feedback.alreadyAdded' => 'Questo indirizzo Lightning è già configurato',
			'nfc.feedback.walletAdded' => 'Wallet Lightning aggiunto dal tag NFC',
			'nfc.errors.disabled' => 'NFC disattivato su questo dispositivo',
			'nfc.errors.unsupported' => 'NFC non disponibile su questo dispositivo',
			'nfc.errors.reading' => ({required Object details}) => 'Scansione NFC non riuscita: ${details}',
			'offers.takerBank.title' => 'In quale app bancaria genererai il codice?',
			'offers.takerBank.subtitle' => 'Il maker può prelevare al bancomat di una qualsiasi di queste banche. Scegli la banca nella cui app genererai il codice.',
			'offers.takerBank.validity' => ({required Object minutes}) => 'Codice valido ${minutes} min',
			'offers.details.yourOffer' => 'La tua offerta:',
			'offers.details.selectedOffer' => 'Offerta:',
			'offers.details.activeOffer' => 'Hai un\'offerta attiva:',
			'offers.details.finishedOffers' => 'Offerte completate',
			'offers.details.noAvailable' => 'Nessuna offerta disponibile.',
			'offers.details.noAvailableTip' => ({required Object app}) => 'Suggerimento: condividi ${app} nella tua community e tra i tuoi amici per aumentare gli ordini su ${app}.',
			'offers.details.noSuccessfulTrades' => 'Nessuna transazione completata.',
			'offers.details.loadingDetails' => 'Caricamento dettagli offerta...',
			'offers.details.amount' => ({required Object amount}) => 'Importo: ${amount} satoshi',
			'offers.details.amountWithCurrency' => ({required Object amount, required Object currency}) => '${amount} ${currency}',
			'offers.details.makerFee' => ({required Object fee}) => 'Commissione: ${fee} sats',
			'offers.details.takerFee' => ({required Object fee}) => 'Commissione: ${fee} sats',
			'offers.details.subtitle' => ({required Object sats, required Object fee, required Object status}) => '${sats} + ${fee} (commissione) satoshi\nStato: ${status}',
			'offers.details.subtitleWithDate' => ({required Object sats, required Object fee, required Object status, required Object date}) => '${sats} + ${fee} (commissione) satoshi\nStato: ${status}\nPagato: ${date}',
			'offers.details.activeSubtitle' => ({required Object status, required Object amount}) => 'Stato: ${status}\nImporto: ${amount} satoshi',
			'offers.details.id' => ({required Object id}) => 'ID Offerta: ${id}...',
			'offers.details.created' => ({required Object dateTime}) => 'Creata: ${dateTime}',
			'offers.details.takenAfter' => ({required Object duration}) => 'Accettata dopo: ${duration}',
			'offers.details.paidAfter' => ({required Object duration}) => 'Pagata dopo: ${duration}',
			'offers.details.exchangeRate' => 'Tasso di Cambio',
			'offers.details.amountLabel' => 'Importo',
			'offers.details.makerFeeLabel' => 'Commissione maker',
			'offers.details.takerFeeLabel' => 'Commissione taker',
			'offers.details.feeLabel' => 'Commissione',
			'offers.details.statusLabel' => 'Stato',
			'offers.details.youllReceive' => 'Riceverai',
			'offers.details.coordinator' => 'Coordinatore',
			'offers.details.categoryLabel' => 'Categoria',
			'offers.details.categories.physicalShop' => 'Negozio, caffè o ristorante',
			'offers.details.categories.atmCashout' => 'Prelievo contanti da ATM',
			'offers.details.categories.onlineService' => 'Prodotto o servizio online',
			'offers.details.consents.atm' => 'Alcuni ATM aggiungono una commissione extra oltre all\'importo dell\'offerta. Accettando questa offerta, accetti qualsiasi costo bancario aggiuntivo richiesto dall\'ATM.',
			'offers.details.consents.ecommerce' => ({required Object code}) => 'Per vari motivi — come articolo esaurito, correzione di un sovrapprezzo o altri problemi lato commerciante — il commerciante online potrebbe automaticamente restituire denaro sul conto bancario collegato al ${code} che hai generato. Quei fondi arrivano sul tuo conto e non ti appartengono. Se succede, contatta il coordinatore in buona fede e organizza la restituzione dei fondi al maker. Accettando questa offerta, accetti questi termini e giuri solennemente di agire onestamente in tali situazioni.',
			'offers.labels.premium' => 'Premio',
			'offers.labels.premiumBadge' => ({required Object percent}) => '+${percent}% premio',
			'offers.labels.discount' => 'Sconto',
			'offers.labels.discountBadge' => ({required Object percent}) => '-${percent}% sconto',
			'offers.tooltips.takerFeeInfo' => ({required Object feePercent}) => 'Il coordinatore applica una commissione taker del ${feePercent}%. Questo include le commissioni di routing Lightning ed è detratto dall\'importo che ricevi',
			'offers.tooltips.premiumInfoTaker' => 'Un premio significa che questa offerta è prezzata sopra il mercato. Per lo stesso importo fiat, il maker blocca meno sat nella fattura hold, quindi paghi sopra il mercato e ricevi meno sat rispetto al tasso di mercato. Il premio massimo è impostato dal coordinatore.',
			'offers.tooltips.discountInfoTaker' => 'Uno sconto significa che questa offerta è prezzata sotto il mercato. Per lo stesso importo fiat, il maker blocca più sat nella fattura hold, quindi ricevi più sat rispetto al tasso di mercato. Lo sconto massimo è impostato dal coordinatore.',
			'offers.tooltips.ratesFetchedAt' => 'Recuperato alle',
			'offers.tooltips.ratesSources' => 'Fonti tasso medio',
			'offers.actions.take' => 'ACCETTA',
			'offers.actions.takeOffer' => 'Accetta Offerta',
			'offers.actions.resume' => ({required Object code}) => 'INSERISCI ${code}',
			'offers.actions.cancel' => 'Annulla offerta',
			'offers.actions.view' => 'Visualizza dettagli',
			'offers.status.created' => 'Creata',
			'offers.status.funded' => 'Finanziata',
			'offers.status.expired' => 'Scaduta',
			'offers.status.cancelled' => 'Annullata',
			'offers.status.reserved' => 'Riservata',
			'offers.status.blikReceived' => ({required Object code}) => '${code} Inviato',
			'offers.status.blikSentToMaker' => ({required Object code}) => '${code} Ricevuto',
			'offers.status.expiredBlik' => ({required Object code}) => '${code} Scaduto',
			'offers.status.expiredSentBlik' => ({required Object code}) => '${code} Scaduto',
			'offers.status.takerCharged' => 'Taker Addebitato',
			'offers.status.invalidBlik' => ({required Object code}) => '${code} Non Valido',
			'offers.status.conflict' => 'Conflitto',
			'offers.status.dispute' => 'Disputa',
			'offers.status.refundedMaker' => 'Maker rimborsato',
			'offers.status.refundingMaker' => 'Rimborso del maker',
			'offers.status.makerConfirmed' => 'Confermata',
			'offers.status.settled' => 'Conclusa',
			'offers.status.payingTaker' => 'Pagamento wTaker',
			'offers.status.takerPaymentFailed' => 'Taker s1Pagamento Fallito',
			'offers.status.takerPaid' => 'Taker Pagato',
			'offers.status.unknownStatus' => 'Sconosciuto',
			'offers.statusMessages.reserved' => 'Offerta riservata dal Taker!',
			'offers.statusMessages.cancelled' => 'Offerta annullata con successo.',
			'offers.statusMessages.cancelledOrExpired' => 'L\'offerta è stata annullata o è scaduta.',
			'offers.statusMessages.noLongerAvailable' => ({required Object status}) => 'L\'offerta non è più disponibile (Stato: ${status}).',
			'offers.progress.waitingForTaker' => ({required Object time}) => 'In attesa del taker: ${time}',
			'offers.progress.reserved' => ({required Object seconds}) => 'Riservata: ${seconds} s rimanenti',
			'offers.progress.confirming' => ({required Object seconds}) => 'Conferma in corso: ${seconds} s rimanenti',
			'offers.errors.loading' => ({required Object details}) => 'Errore nel caricamento delle offerte: ${details}',
			'offers.errors.loadingDetails' => ({required Object details}) => 'Errore nel caricamento dei dettagli dell\'offerta: ${details}',
			'offers.errors.detailsMissing' => 'Errore: Dettagli dell\'offerta mancanti o non validi.',
			'offers.errors.detailsNotLoaded' => 'Impossibile caricare i dettagli dell\'offerta.',
			'offers.errors.notFound' => 'Errore: Offerta non trovata.',
			'offers.errors.unexpectedState' => 'Errore: L\'offerta è in uno stato imprevisto.',
			'offers.errors.unexpectedStateWithStatus' => ({required Object status}) => 'L\'offerta è in uno stato imprevisto (${status}). Riprova o contatta l\'assistenza.',
			'offers.errors.invalidStatus' => 'L\'offerta ha uno stato non valido.',
			'offers.errors.couldNotIdentify' => 'Errore: Impossibile identificare l\'offerta da annullare.',
			'offers.errors.cannotBeCancelled' => ({required Object status}) => 'L\'offerta non può essere annullata nello stato attuale (${status}).',
			'offers.errors.failedToCancel' => ({required Object details}) => 'Impossibile annullare l\'offerta: ${details}',
			'offers.errors.activeDetailsLost' => 'Errore: Dettagli dell\'offerta attiva persi.',
			'offers.errors.checkingActive' => ({required Object details}) => 'Errore nel controllo delle offerte attive: ${details}',
			'offers.errors.cannotResume' => ({required Object status}) => 'Impossibile riprendere l\'offerta nello stato: ${status}',
			'offers.errors.cannotResumeTaker' => ({required Object status}) => 'Impossibile riprendere l\'offerta taker nello stato: ${status}',
			'offers.errors.resuming' => ({required Object details}) => 'Errore nel riprendere l\'offerta: ${details}',
			'offers.errors.makerPublicKeyNotFound' => 'Chiave pubblica del maker non trovata',
			'offers.errors.takerPublicKeyNotFound' => 'Chiave pubblica del taker non trovata.',
			'offers.errors.atmConsentRequired' => 'Accetta la condizione sulla commissione ATM prima di prendere questa offerta.',
			'offers.errors.ecommerceConsentRequired' => 'Accetta la condizione di restituzione del rimborso ecommerce prima di prendere questa offerta.',
			'offers.errors.cannotTakeOwnOffer' => 'Non puoi prendere la tua stessa offerta.',
			'offers.success.title' => 'Offerta completata',
			'offers.success.headline' => 'Pagamento confermato!',
			'offers.success.subtitle' => 'Il taker verrà pagato ora.',
			'offers.success.detailsTitle' => 'Dettagli offerta:',
			'offers.success.duration' => ({required Object time}) => 'L\'offerta è stata completata in ${time}.',
			'reservations.actions.cancel' => 'Annulla prenotazione',
			'reservations.feedback.cancelled' => 'Prenotazione annullata.',
			'reservations.errors.cancelling' => ({required Object error}) => 'Impossibile annullare la prenotazione: ${error}',
			'reservations.errors.failedToReserve' => ({required Object details}) => 'Impossibile riservare l\'offerta: ${details}',
			'reservations.errors.failedNoTimestamp' => 'Impossibile riservare l\'offerta (timestamp mancante).',
			'reservations.errors.timestampMissing' => 'Timestamp della prenotazione offerta mancante.',
			'reservations.errors.notReserved' => ({required Object status}) => 'L\'offerta non è più nello stato riservato (${status}).',
			'exchange.labels.enterAmount' => ({required Object currency}) => 'Inserisci l\'importo (${currency}) da pagare:',
			'exchange.labels.equivalent' => ({required Object sats}) => '≈ ${sats} satoshi',
			'exchange.labels.rate' => ({required Object rate, required Object currency}) => 'Tasso di cambio ≈ ${rate} ${currency}/BTC',
			'exchange.feedback.fetching' => 'Recupero tasso di cambio...',
			'exchange.errors.fetchingRate' => 'Impossibile recuperare il tasso di cambio.',
			'exchange.errors.invalidFormat' => 'Formato numero non valido',
			'exchange.errors.mustBePositive' => 'L\'importo deve essere positivo',
			'exchange.errors.invalidFeePercentage' => 'Percentuale commissione non valida',
			'exchange.errors.tooLowFiat' => ({required Object minAmount, required Object currency}) => 'L\'importo è troppo basso. Il minimo è ${minAmount} ${currency}.',
			'exchange.errors.tooHighFiat' => ({required Object maxAmount, required Object currency}) => 'L\'importo è troppo alto. Il massimo è ${maxAmount} ${currency}.',
			'exchange.errors.atmNotDispensable' => ({required Object notes}) => 'Il bancomat non può erogare questo importo. Usa una combinazione di banconote: ${notes}.',
			'exchange.errors.atmOverBankLimit' => ({required Object bank, required Object limit, required Object currency}) => '${bank} eroga al massimo ${limit} ${currency} per prelievo.',
			'coordinator.bolt12.title' => 'Supporto BOLT12',
			'coordinator.bolt12.body' => 'Questo coordinatore può pagare i portafogli che ricevono pagamenti tramite offerte BOLT12. Puoi usare questi portafogli per i pagamenti ai taker o i rimborsi ai maker.',
			'coordinator.bolt12.details' => 'Un’offerta BOLT12 è una richiesta di pagamento Lightning riutilizzabile che puoi condividere come testo o codice QR. La stessa offerta può ricevere più pagamenti, quindi non devi creare e condividere una nuova richiesta ogni volta. Il tuo portafoglio di ricezione deve supportare le offerte BOLT12.',
			'coordinator.bolt12.learnMore' => 'Scopri di più su bolt12.org',
			'coordinator.title' => 'Coordinatori',
			'coordinator.info.fee' => 'commissione',
			'coordinator.info.rangeDisplay' => ({required Object minAmount, required Object maxAmount, required Object currency}) => 'Importo: ${minAmount}-${maxAmount} ${currency}',
			'coordinator.info.feeDisplay' => ({required Object fee}) => '${fee}% commissione',
			'coordinator.selector.loading' => 'Caricamento Coordinatori...',
			'coordinator.selector.errorLoading' => 'Errore nel Caricamento Coordinatori',
			'coordinator.selector.choose' => 'Scegli Coordinatore',
			'coordinator.selector.viewNostrProfile' => 'Visualizza profilo Nostr',
			'coordinator.selector.unresponsive' => 'Questo coordinatore non risponde',
			'coordinator.selector.waitingResponse' => 'In attesa della risposta del coordinatore',
			'coordinator.selector.termsAccept' => 'Accetto i ',
			'coordinator.selector.termsOfUsage' => 'Termini di utilizzo',
			'coordinator.dialog.makerFee' => 'Commissione Maker',
			'coordinator.dialog.takerFee' => 'Commissione Taker',
			'coordinator.dialog.amountRange' => 'Range Importo',
			'coordinator.dialog.reservationTime' => 'Tempo di Prenotazione',
			'coordinator.dialog.currencies' => 'Valute',
			'coordinator.dialog.viewTerms' => 'Visualizza Termini',
			'coordinator.details.title' => 'Coordinatore',
			'coordinator.details.relaysInUse' => 'Relay in uso',
			'coordinator.details.relaysInUseHint' => 'Tutta la comunicazione con questo coordinatore passa per questi relay (dalla sua lista NIP-65).',
			'coordinator.details.noRelays' => 'Nessun relay ancora noto',
			'coordinator.details.makerFee' => 'Commissione maker',
			'coordinator.details.takerFee' => 'Commissione taker',
			'coordinator.details.amountRange' => 'Intervallo importo',
			'coordinator.details.maxPremium' => 'Premio max',
			'coordinator.details.maxPremiumInfoTitle' => 'Premio',
			'coordinator.details.maxPremiumInfoBody' => 'Il premio è un sovrapprezzo opzionale rispetto al tasso di mercato che un maker può impostare su un\'offerta. Con un premio, il maker blocca meno satoshi per lo stesso importo in fiat, quindi il taker paga sopra il mercato e il maker trattiene la differenza. Questo valore è il premio massimo che questo coordinatore consente sulle sue offerte.',
			'coordinator.details.premiumRange' => 'Intervallo del premio',
			'coordinator.details.premiumRangeInfoBody' => 'In questo intervallo un maker può impostare un premio (prezzo sopra il mercato) o uno sconto (prezzo sotto il mercato). Con uno sconto, il maker blocca più satoshi per lo stesso importo in fiat, quindi il taker riceve più satoshi rispetto al tasso di mercato. Con un premio, blocca meno satoshi e trattiene la differenza.',
			'coordinator.details.reservationTime' => 'Tempo di prenotazione',
			'coordinator.details.currencies' => 'Valute',
			'coordinator.details.paymentSystem' => 'Sistema di pagamento',
			'coordinator.details.version' => 'Versione',
			'coordinator.details.yourOffers' => 'Le tue offerte',
			'coordinator.details.successfulOffers' => 'Offerte riuscite (30g)',
			'coordinator.details.statusOnline' => 'Online',
			'coordinator.details.statusOffline' => 'Offline',
			'coordinator.details.statusUnknown' => 'Sconosciuto',
			'coordinator.details.openNostrProfile' => 'Apri profilo Nostr',
			'coordinator.details.termsOfUsage' => 'Termini di utilizzo',
			'coordinator.coldStart.title' => 'Scoperta dei coordinatori',
			'coordinator.coldStart.body' => ({required Object app}) => '${app} sta trovando coordinatori pubblici, controllando quali sono raggiungibili e abilitando per te un piccolo set predefinito.',
			'coordinator.coldStart.settingsHint' => 'Puoi cambiare i coordinatori abilitati più tardi nelle Impostazioni.',
			'coordinator.coldStart.ok' => 'OK',
			'coordinator.coldStart.discovered' => 'Scoperti',
			'coordinator.coldStart.candidates' => 'Candidati',
			'coordinator.coldStart.enabled' => 'Abilitati',
			'coordinator.coldStart.recordsTitle' => 'Coordinatori attuali',
			'coordinator.coldStart.recordEnabled' => 'Abilitato',
			'coordinator.coldStart.recordHealthyCandidate' => 'Candidato raggiungibile',
			'coordinator.coldStart.recordOfflineCandidate' => 'Candidato offline',
			'coordinator.coldStart.recordChecking' => 'Controllo',
			'coordinator.coldStart.recordDiscovered' => 'Scoperto',
			'coordinator.coldStart.phases.loadingMuteList' => 'Caricamento filtri coordinatori',
			'coordinator.coldStart.phases.discovering' => 'Scoperta coordinatori su Nostr',
			'coordinator.coldStart.phases.loadingProfiles' => 'Caricamento profili coordinatori',
			'coordinator.coldStart.phases.loadingStats' => 'Lettura cronologia coordinatori',
			'coordinator.coldStart.phases.checkingHealth' => 'Controllo stato coordinatori',
			'coordinator.coldStart.phases.finalizing' => 'Abilitazione coordinatori predefiniti',
			'coordinator.coldStart.phases.completed' => 'Fatto',
			'coordinator.management.title' => 'Gestione Coordinatori',
			'coordinator.management.availableCoordinators' => 'Coordinatori',
			'coordinator.management.noCoordinators' => 'Nessun coordinatore trovato.',
			'coordinator.management.online' => 'Online',
			'coordinator.management.unknownOffline' => 'Sconosciuto/Offline',
			'coordinator.management.openNostrProfile' => 'Apri Profilo Nostr',
			'coordinator.management.enable' => 'Abilita',
			'coordinator.management.remove' => 'Rimuovi',
			'coordinator.management.addCustomWhitelist' => 'Aggiungi coordinatore personalizzato',
			'coordinator.management.addCustomWhitelistHint' => 'npub1...',
			'coordinator.management.add' => 'Aggiungi',
			'coordinator.management.coordinatorDisabled' => 'Coordinatore disabilitato',
			'coordinator.management.coordinatorEnabled' => 'Coordinatore abilitato',
			'coordinator.management.coordinatorAdded' => 'Coordinatore aggiunto alla whitelist personalizzata',
			'coordinator.management.coordinatorRemoved' => 'Coordinatore rimosso dalla whitelist personalizzata',
			'coordinator.management.coordinatorAddInfoUnavailable' => 'Nessuna informazione sul coordinatore trovata sui relay. Coordinatore non aggiunto.',
			'coordinator.management.pleaseEnterNpub' => 'Inserisci un npub',
			'coordinator.management.error' => 'Errore',
			'coordinator.management.metricYourOffers' => 'Le tue offerte',
			'coordinator.management.metricYourOffersTooltip' => 'Numero di offerte che hai completato con successo con questo coordinatore.',
			'coordinator.management.metricNetworkOffers' => 'Offerte (30g)',
			'coordinator.management.metricNetworkOffersTooltip' => 'Offerte risolte con successo da questo coordinatore tra tutti gli utenti negli ultimi 30 giorni.',
			'disputeChat.viewHistory' => 'Visualizza cronologia disputa',
			'disputeChat.historyTitle' => 'Cronologia disputa',
			'disputeChat.ruledForMaker' => 'Decisione a favore del Maker',
			'disputeChat.ruledForTaker' => 'Decisione a favore del Taker',
			'disputeChat.legacyChannel' => 'Canale di compatibilità NIP-04 legacy',
			'disputeChat.privateConversation' => 'Conversazione privata con il coordinatore',
			'disputeChat.noMessages' => 'Ancora nessun messaggio.',
			'disputeChat.replyHint' => 'Rispondi qui',
			'disputeChat.readOnly' => 'La cronologia di questa controversia risolta è in sola lettura.',
			'disputeChat.evidenceDeadline.title' => 'Scadenza per l’invio delle prove',
			'disputeChat.evidenceDeadline.remaining' => ({required Object time}) => 'Fornisci le prove a sostegno della tua posizione entro ${time}. Dopo la scadenza, il coordinatore può decidere a favore della controparte in base alle prove disponibili.',
			'disputeChat.evidenceDeadline.expired' => 'Il periodo per le prove è terminato. Il coordinatore può ora decidere in base alle prove disponibili.',
			'disputeChat.evidenceDeadline.period' => ({required Object time}) => 'Il coordinatore concede fino a ${time} per le prove dopo l’apertura della disputa. Il conto alla rovescia inizierà quando sarà disponibile l’orario della disputa.',
			'disputeChat.tooltips.refresh' => 'Aggiorna messaggi',
			'disputeChat.tooltips.attachEvidence' => 'Allega prova di pagamento',
			'disputeChat.tooltips.send' => 'Invia messaggio',
			'disputeChat.errors.accountNotReady' => 'La messaggistica privata sarà disponibile quando il tuo account Nostr sarà pronto.',
			'disputeChat.errors.subscriptionFailed' => 'Connessione ai messaggi privati non riuscita. Aggiorna la conversazione.',
			'disputeChat.errors.decryptFailed' => 'Non è stato possibile decifrare un messaggio privato.',
			'disputeChat.errors.operationFailed' => 'L’operazione di messaggistica privata non è riuscita. Riprova.',
			'disputeChat.errors.nostrNotInitialized' => 'Nostr non è inizializzato.',
			'disputeChat.errors.attachmentsRequireNip17' => 'Gli allegati sono disponibili solo nel canale NIP-17.',
			'receivingInvoice.errors.walletUnavailable' => 'Il servizio wallet non è disponibile.',
			'receivingInvoice.errors.noBolt11' => 'Il wallet non ha restituito una fattura BOLT11.',
			'maker.refundInvoice.title' => 'Il coordinatore ha deciso a tuo favore',
			'maker.refundInvoice.instructions' => ({required Object amount}) => 'Scegli un wallet di ricezione o incolla una fattura Lightning di esattamente ${amount} per il rimborso.',
			'maker.refundInvoice.invoiceLabel' => 'Fattura di rimborso con importo esatto',
			'maker.refundInvoice.submit' => 'Invia fattura di rimborso',
			'maker.refundInvoice.addWallet' => 'Aggiungi un nuovo wallet',
			'maker.refundInvoice.noReceivingWallet' => 'Non è configurato alcun wallet di ricezione. Aggiungine uno o incolla una fattura da un altro wallet.',
			'maker.refundInvoice.paymentFailed' => 'Il precedente tentativo di rimborso non è riuscito. Scegli un altro wallet o invia una nuova fattura.',
			'maker.refundInvoice.submitFailed' => ({required Object details}) => 'Impossibile inviare la fattura di rimborso: ${details}',
			'maker.refundInvoice.errors.backendUnavailable' => 'Il servizio di pagamento Lightning non è disponibile.',
			'maker.refundInvoice.errors.missing' => 'Inserisci una fattura di rimborso.',
			'maker.refundInvoice.errors.invalid' => 'Inserisci una fattura di rimborso BOLT11 valida.',
			'maker.refundInvoice.errors.wrongNetwork' => 'La fattura di rimborso appartiene alla rete Lightning errata.',
			'maker.refundInvoice.errors.wrongAmount' => 'La fattura di rimborso deve contenere l’importo esatto del rimborso.',
			'maker.refundInvoice.errors.invalidExpiry' => 'La fattura di rimborso ha una scadenza non valida.',
			'maker.refundInvoice.errors.futureTimestamp' => 'La data della fattura di rimborso è nel futuro.',
			'maker.refundInvoice.errors.expired' => 'La fattura di rimborso è scaduta. Generane una nuova.',
			'maker.refundInvoice.errors.invalidPaymentHash' => 'La fattura di rimborso non contiene un hash di pagamento valido.',
			'maker.refundInvoice.errors.reusedInvoice' => 'Usa una nuova fattura; la fattura dell’offerta non può ricevere il rimborso.',
			'maker.refundInvoice.errors.unsupportedNetwork' => 'Questa rete Lightning non è supportata.',
			'maker.refundInvoice.errors.unknown' => 'Controlla la fattura e riprova.',
			'maker.roleSelection.button' => 'PAGA con Lightning',
			'maker.amountForm.progress.step1' => '1. Crea Offerta',
			'maker.amountForm.progress.step2' => '2. Attendi Taker',
			'maker.amountForm.progress.step3' => ({required Object code}) => '3. Usa ${code}',
			'maker.amountForm.labels.coordinator' => 'Coordinatore',
			'maker.amountForm.labels.category' => 'Categoria',
			'maker.amountForm.labels.exchangeRate' => 'Tasso di Cambio',
			'maker.amountForm.labels.fee' => 'Commissione',
			'maker.amountForm.labels.satoshisToPay' => 'Importo da Pagare',
			'maker.amountForm.labels.enterAmount' => 'Inserisci importo',
			'maker.amountForm.labels.customAmount' => 'Personalizzato',
			'maker.amountForm.labels.tapToSelect' => 'Tocca per selezionare',
			'maker.amountForm.labels.premium' => 'Premio',
			'maker.amountForm.labels.discount' => 'Sconto',
			'maker.amountForm.actions.generateInvoice' => 'Genera Fattura',
			'maker.amountForm.bank.label' => 'Banca',
			'maker.amountForm.bank.required' => 'Scegli una banca',
			'maker.amountForm.bank.shortValidityWarning' => ({required Object minutes}) => 'Il codice di questa banca è valido solo ${minutes} min — vai al bancomat prima di prenotare.',
			'maker.amountForm.bank.multiHint' => 'Seleziona ogni banca con un bancomat vicino a te. L\'offerta va al primo che la accetta da una qualsiasi di esse.',
			'maker.amountForm.twintScan.cardTitle' => ({required Object code}) => 'Scansiona QR e importo ${code}',
			'maker.amountForm.twintScan.cardBody' => 'Punta la fotocamera verso la schermata di pagamento. L\'app compilerà automaticamente il codice e, quando visibile, l\'importo.',
			'maker.amountForm.twintScan.scanButton' => 'Scansiona con la fotocamera',
			'maker.amountForm.twintScan.manualButton' => 'Inserisci manualmente',
			'maker.amountForm.twintScan.codeLabel' => ({required Object code}) => 'Codice ${code}',
			'maker.amountForm.twintScan.rescan' => 'Scansiona di nuovo',
			'maker.amountForm.twintScan.helperFilled' => ({required Object code}) => 'Il taker vedrà questo codice e lo inserirà in ${code}.',
			'maker.amountForm.twintScan.helperEmpty' => ({required Object digits}) => 'Scansiona per compilare automaticamente, oppure inserisci manualmente il codice di ${digits} cifre.',
			'maker.amountForm.tooltips.feeInfo' => ({required Object feePercent}) => 'Il coordinatore applica una commissione maker del ${feePercent}%. Questa commissione viene detratta dal tuo pagamento Lightning.',
			'maker.amountForm.tooltips.payInfo' => 'Questo calcolo si basa sui tassi di cambio recuperati dal client. Il coordinatore calcolerà l\'importo esatto, e l\'importo della fattura sarà quello finale e definitivo da pagare.',
			'maker.amountForm.tooltips.premiumInfo' => 'Un premio opzionale ti permette di vendere i tuoi sat sopra il prezzo di mercato. Il premio riduce i sat bloccati nella tua fattura hold per lo stesso importo fiat, così il taker paga sopra il mercato e tu trattieni la differenza. Predefinito disattivato (0%). Il premio massimo è impostato dal coordinatore selezionato.',
			'maker.amountForm.tooltips.discountInfo' => 'Uno sconto opzionale ti permette di vendere i tuoi sat sotto il prezzo di mercato, rendendo la tua offerta più interessante per i taker. Lo sconto aumenta i sat bloccati nella tua fattura hold per lo stesso importo fiat, quindi il taker riceve più sat rispetto al tasso di mercato. Predefinito disattivato (0%). Lo sconto massimo è impostato dal coordinatore selezionato.',
			'maker.amountForm.category.label' => 'Categoria offerta',
			'maker.amountForm.category.unsupportedForSystem' => ({required Object system}) => '${system} non supporta questa categoria.',
			'maker.amountForm.category.options.physicalShop' => 'Negozio, caffè o ristorante',
			'maker.amountForm.category.options.atmCashout' => 'Prelievo contanti da ATM',
			'maker.amountForm.category.options.onlineService' => 'Prodotto o servizio online',
			'maker.amountForm.category.shortLabels.shop' => 'Negozio',
			'maker.amountForm.category.shortLabels.atm' => 'ATM',
			'maker.amountForm.category.shortLabels.online' => 'Online',
			'maker.amountForm.category.atmHint' => 'I taker vedranno che questa offerta serve per un prelievo ATM e potrebbero evitarla se la loro banca applica commissioni aggiuntive.',
			'maker.amountForm.category.physicalShopHint' => ({required Object app, required Object code}) => 'Il posto ideale per usare ${app} è una cassa self-service — poiché aspettare che un taker riservi, generi e confermi il codice ${code} potrebbe richiedere un paio di minuti. Funziona benissimo in negozi, caffè e ristoranti. Se ti senti abbastanza coraggioso da far aspettare un cassiere normale (e le persone in coda dietro di te) quei pochi minuti, complimenti.',
			'maker.amountForm.category.ecommerceWarningTitle' => 'Rischio rimborso negozio online',
			'maker.amountForm.category.ecommerceWarningBody' => ({required Object code}) => 'Per vari motivi — come articolo esaurito, correzione di un sovrapprezzo o altri problemi lato commerciante — il negozio online potrebbe emettere automaticamente un rimborso sul conto bancario collegato al ${code}, che è il conto del taker. Il coordinatore non può obbligare il taker a restituire quei fondi a te.',
			'maker.amountForm.category.ecommerceConfirmation' => 'Capisco il rischio di rimborso e aggiungerò una nota all\'ordine per chiedere al commerciante di rimborsare su un conto diverso se necessario.',
			'maker.amountForm.category.whyThisIsNeeded' => 'perché è necessario?',
			'maker.amountForm.onboarding.titlePrefix' => 'Novità',
			'maker.amountForm.onboarding.title' => 'Scegli la categoria dell\'offerta',
			'maker.amountForm.onboarding.body' => 'Prima di generare la fattura, scegli la categoria che descrive meglio ciò che stai pagando.',
			'maker.amountForm.onboarding.showWhy' => 'Perché è importante?',
			'maker.amountForm.onboarding.hideWhy' => 'Nascondi dettagli',
			'maker.amountForm.onboarding.whyTitle' => 'La categoria giusta aiuta i taker a decidere in modo sicuro',
			'maker.amountForm.onboarding.whyBody' => 'Situazioni diverse comportano aspettative e rischi diversi. I prelievi ATM possono includere commissioni bancarie extra, mentre gli acquisti online possono avere casi particolari sui rimborsi. Selezionare la categoria corretta dà ai taker il contesto necessario prima di accettare la tua offerta.',
			'maker.amountForm.onboarding.cta' => 'Ho capito',
			'maker.amountForm.errors.initiating' => ({required Object details}) => 'Errore nell\'avvio dell\'offerta: ${details}',
			'maker.amountForm.errors.publicKeyNotLoaded' => 'Errore: Chiave pubblica non ancora caricata.',
			'maker.amountForm.errors.noCoordinatorMatchesAmount' => 'Nessun coordinatore supporta questo importo. Prova con un valore diverso.',
			'maker.amountForm.errors.categoryRequired' => 'Seleziona una categoria per l\'offerta.',
			'maker.amountForm.errors.ecommerceConfirmationRequired' => 'Conferma il rischio di rimborso del negozio online prima di continuare.',
			'maker.payInvoice.title' => 'Paga questa fattura Hold:',
			'maker.payInvoice.actions.copy' => 'Copia Fattura',
			'maker.payInvoice.actions.payInWallet' => 'Apri nel Wallet Esterno',
			'maker.payInvoice.actions.connectWallet' => 'Connetti Wallet',
			'maker.payInvoice.actions.payWithNwc' => 'Paga',
			'maker.payInvoice.actions.paying' => 'Pagamento in corso...',
			'maker.payInvoice.feedback.copied' => 'Fattura copiata negli appunti!',
			'maker.payInvoice.feedback.waitingConfirmation' => 'In attesa della conferma del pagamento...',
			'maker.payInvoice.feedback.nwcConnected' => 'Wallet NWC connesso!',
			'maker.payInvoice.feedback.nwcPaymentSuccess' => 'Pagamento riuscito!',
			'maker.payInvoice.errors.couldNotOpenApp' => 'Impossibile aprire l\'app Lightning per la fattura.',
			'maker.payInvoice.errors.openingApp' => ({required Object details}) => 'Errore nell\'apertura dell\'app Lightning: ${details}',
			'maker.payInvoice.errors.publicKeyNotAvailable' => 'La chiave pubblica non è disponibile.',
			'maker.payInvoice.errors.couldNotFetchActive' => 'Impossibile recuperare i dettagli dell\'offerta attiva. Potrebbe essere scaduta.',
			'maker.payInvoice.errors.nwcPaymentFailed' => ({required Object details}) => 'Pagamento fallito: ${details}',
			'maker.payInvoice.errors.nwcNotConnected' => 'Wallet NWC non connesso',
			'maker.payInvoice.errors.insufficientBalance' => ({required Object required, required Object available}) => 'Saldo insufficiente. Necessari ${required} sats, disponibili ${available} sats',
			'maker.payInvoice.errors.cancelOfferAlreadyFunded' => 'Il coordinatore segnala che questa offerta è già finanziata. Non può essere annullata ora.',
			'maker.payInvoice.errors.cancelFailed' => ({required Object details}) => 'Impossibile annullare l\'offerta: ${details}',
			'maker.waitTaker.message' => 'In attesa che un Taker riservi la tua offerta...',
			'maker.waitTaker.progressLabel' => ({required Object time}) => 'In attesa del taker: ${time}',
			'maker.waitTaker.errorActiveOfferDetailsLost' => 'Errore: Dettagli dell\'offerta attiva persi.',
			'maker.waitTaker.errorFailedToRetrieveBlik' => ({required Object code}) => 'Errore: Impossibile recuperare il codice ${code}.',
			'maker.waitTaker.errorRetrievingBlik' => ({required Object code, required Object details}) => 'Errore nel recupero del codice ${code}: ${details}',
			'maker.waitTaker.offerNoLongerAvailable' => ({required Object status}) => 'L\'offerta non è più disponibile (Stato: ${status}).',
			'maker.waitTaker.errorCouldNotIdentifyOffer' => 'Errore: Impossibile identificare l\'offerta da annullare.',
			'maker.waitTaker.offerCannotBeCancelled' => ({required Object status}) => 'L\'offerta non può essere annullata nello stato attuale (${status}).',
			'maker.waitTaker.offerCancelledSuccessfully' => 'Offerta annullata con successo.',
			'maker.waitTaker.failedToCancelOffer' => ({required Object details}) => 'Impossibile annullare l\'offerta: ${details}',
			'maker.waitTaker.offerExpiredTitle' => 'Offerta scaduta',
			'maker.waitTaker.offerExpiredMessage' => 'Nessun taker ha riservato la tua offerta in tempo.',
			'maker.waitTaker.recreateOffer' => 'Nuova offerta — stesso importo',
			'maker.waitForBlik.title' => ({required Object code}) => 'In attesa di ${code}',
			'maker.waitForBlik.messageInfo' => 'Il Taker ha riservato l\'offerta!',
			'maker.waitForBlik.messageWaiting' => ({required Object code}) => 'In attesa del codice ${code}...',
			'maker.waitForBlik.progressLabel' => ({required Object seconds}) => 'Riservata: ${seconds} s rimanenti',
			'maker.confirmPayment.title' => ({required Object code}) => 'Codice ${code} ricevuto!',
			'maker.confirmPayment.retrieving' => ({required Object code}) => 'Recupero codice ${code}...',
			'maker.confirmPayment.instructions' => 'Inserisci questo codice nel terminale di pagamento. Quando il Taker conferma nella sua app bancaria e il pagamento va a buon fine, premi Conferma qui sotto.',
			'maker.confirmPayment.instruction1' => ({required Object code}) => 'Inserisci il codice nella richiesta di pagamento ${code}.',
			'maker.confirmPayment.instruction2' => 'Attendi che il Taker confermi il pagamento nella sua app.',
			'maker.confirmPayment.instruction3' => 'Quando il pagamento va a buon fine, premi Conferma qui sotto:',
			'maker.confirmPayment.mbwayAtmInstructions' => ({required Object amount, required Object minutes}) => 'Per prelevare ${amount} €, recati al MULTIBANCO più vicino, premi il tasto verde e scegli l\'opzione "Levantar Dinheiro" (Preleva contante). Inserisci il codice. Questo codice è valido per ${minutes} minuti.',
			'maker.confirmPayment.takerChargedWarning' => ({required Object code}) => 'Il taker ha segnalato che il pagamento ${code} è stato addebitato sul suo conto bancario. Se lo contrassegni come non valido, si creerà un conflitto.',
			'maker.confirmPayment.autoConfirmInfo' => ({required Object code}) => 'A meno che tu non contrassegni il ${code} come non valido, il pagamento sarà confermato automaticamente e il taker pagato allo scadere di questo timer.',
			'maker.confirmPayment.autoConfirmCountdown' => ({required Object time}) => 'Conferma automatica tra ${time}',
			'maker.confirmPayment.expiredTitle' => ({required Object code}) => 'Codice ${code} Scaduto',
			'maker.confirmPayment.expiredWarning' => ({required Object code}) => 'Il codice ${code} è scaduto. Devi confermare manualmente lo stato del pagamento:',
			'maker.confirmPayment.expiredInstruction1' => ({required Object code}) => 'Se il pagamento ${code} è andato a buon fine e hai completato l\'acquisto, clicca "Conferma pagamento riuscito" qui sotto.',
			'maker.confirmPayment.expiredInstruction2' => ({required Object code}) => 'Se il pagamento ${code} è fallito o non è stato completato, clicca "Codice ${code} Non Valido" qui sotto.',
			'maker.confirmPayment.actions.confirm' => 'Conferma pagamento riuscito',
			'maker.confirmPayment.actions.markInvalid' => ({required Object code}) => 'Codice ${code} Non Valido',
			'maker.confirmPayment.actions.copyBlik' => ({required Object code}) => 'Copia ${code}',
			'maker.confirmPayment.confirmDialog.title' => 'Confermare il Pagamento?',
			'maker.confirmPayment.confirmDialog.content' => ({required Object code}) => 'Questa azione è irreversibile. Dopo la conferma:\n\n• Il Taker riceverà i fondi immediatamente\n• Il coordinatore non potrà contestare i fondi\n• Non puoi annullare questa azione\n\nConferma solo se il pagamento ${code} è andato a buon fine.',
			'maker.confirmPayment.confirmDialog.cancel' => 'Annulla',
			'maker.confirmPayment.confirmDialog.confirmButton' => 'Sì, Conferma Pagamento',
			'maker.confirmPayment.invalidBlikDisputeDialog.title' => 'Aprire una Disputa?',
			'maker.confirmPayment.invalidBlikDisputeDialog.content' => ({required Object code}) => 'Il taker ha segnalato che il pagamento ${code} è stato addebitato sul suo conto.\n\nContrassegnarlo come non valido aprirà immediatamente una DISPUTA che richiede l\'intervento del coordinatore.\n\n• Potrebbe essere addebitata una commissione per disputa se il verdetto sarà contro di te\n• La fattura hold verrà saldata immediatamente\n• Sarà necessaria una verifica manuale\n\nProcedi solo se sei certo che il pagamento ${code} NON è andato a buon fine.',
			'maker.confirmPayment.invalidBlikDisputeDialog.cancel' => 'Annulla',
			'maker.confirmPayment.invalidBlikDisputeDialog.confirmButton' => 'Sì, Apri Disputa',
			'maker.confirmPayment.feedback.confirmed' => 'Il Maker ha confermato il pagamento.',
			'maker.confirmPayment.feedback.confirmedTakerPaid' => 'Pagamento confermato! Il Taker riceverà i fondi.',
			'maker.confirmPayment.feedback.progressLabel' => ({required Object seconds}) => 'Conferma in corso: ${seconds} s rimanenti',
			'maker.confirmPayment.errors.failedToRetrieve' => ({required Object code}) => 'Errore: Impossibile recuperare il codice ${code}.',
			'maker.confirmPayment.errors.retrieving' => ({required Object code, required Object details}) => 'Errore nel recupero del codice ${code}: ${details}',
			'maker.confirmPayment.errors.missingHashOrKey' => 'Errore: Hash di pagamento o chiave pubblica mancante.',
			'maker.confirmPayment.errors.incorrectState' => ({required Object status}) => 'L\'offerta non è nello stato corretto per la conferma (Stato: ${status})',
			'maker.confirmPayment.errors.confirming' => ({required Object details}) => 'Errore nella conferma del pagamento: ${details}',
			'maker.confirmPayment.errors.invalidState' => 'Errore: Stato dell\'offerta non valido ricevuto.',
			'maker.confirmPayment.errors.internalIncomplete' => 'Errore interno: Dettagli dell\'offerta incompleti.',
			'maker.confirmPayment.errors.notAwaitingConfirmation' => ({required Object status}) => 'L\'offerta non è più in attesa di conferma (Stato: ${status}).',
			'maker.confirmPayment.errors.unexpectedStatus' => 'Stato dell\'offerta inaspettato ricevuto dal server.',
			'maker.invalidBlik.title' => ({required Object code}) => 'Codice ${code} Non Valido',
			'maker.invalidBlik.info' => ({required Object code}) => 'Hai contrassegnato il codice ${code} come non valido. In attesa che il taker fornisca un nuovo codice o avvii una disputa.',
			'maker.conflict.title' => 'Conflitto Offerta',
			'maker.conflict.headline' => 'Conflitto Offerta Segnalato',
			'maker.conflict.body' => ({required Object code}) => 'Hai contrassegnato il codice ${code} come non valido, ma il Taker ha segnalato un conflitto, indicando che ritiene il pagamento andato a buon fine.',
			'maker.conflict.instructions' => 'Conferma l\'esito prima che scada il timer. Se il pagamento è riuscito, confermalo affinché il Taker possa essere pagato. Se non è riuscito, apri una disputa. Se non fai nulla, verrà aperta automaticamente una disputa formale.',
			'maker.conflict.timeoutLabel' => ({required Object time}) => 'La disputa formale si aprirà automaticamente tra ${time}',
			'maker.conflict.actions.back' => 'Torna alla Home',
			'maker.conflict.actions.confirmPayment' => ({required Object code}) => 'Ho sbagliato, conferma che il pagamento ${code} è riuscito',
			'maker.conflict.actions.openDispute' => ({required Object code}) => 'Il pagamento ${code} NON è riuscito, APRI DISPUTA',
			'maker.conflict.actions.submitDispute' => 'Invia Disputa',
			'maker.conflict.disputeDialog.title' => 'Aprire una disputa?',
			'maker.conflict.disputeDialog.content' => 'Aprire una disputa richiede una verifica manuale da parte del coordinatore, che richiederà tempo. Una commissione per disputa sarà addebitata se la disputa sarà risolta contro di te. La fattura hold verrà saldata per evitare che scada. Se la disputa sarà risolta a tuo favore, riceverai un rimborso (meno le commissioni) su un portafoglio a tua scelta.',
			'maker.conflict.disputeDialog.contentDetailed' => 'Aprire una disputa richiederà l\'intervento manuale del coordinatore, che richiede tempo e comporta una commissione per disputa.\n\nLa fattura hold verrà saldata immediatamente per evitare che scada prima della risoluzione della disputa.\n\nSe la disputa sarà risolta a tuo favore, l\'importo in satoshi verrà rimborsato su un portafoglio a tua scelta (meno le commissioni). Assicurati di avere un portafoglio pronto per ricevere.',
			'maker.conflict.disputeDialog.actions.confirm' => 'Apri Disputa',
			'maker.conflict.disputeDialog.actions.cancel' => 'Annulla',
			'maker.conflict.feedback.disputeOpenedSuccess' => 'Disputa aperta con successo. Il coordinatore esaminerà la situazione.',
			'maker.conflict.errors.openingDispute' => ({required Object error}) => 'Errore nell\'apertura della disputa: ${error}',
			'maker.conflict.nostrContact.title' => 'Contatta il Coordinatore su Nostr',
			'maker.conflict.nostrContact.description' => 'Puoi inviare un DM al coordinatore direttamente per assistenza con questa disputa.',
			'maker.conflict.nostrContact.copyNpub' => 'Copia npub',
			'maker.conflict.nostrContact.openProfile' => 'Visualizza Profilo',
			'maker.conflict.nostrContact.npubCopied' => 'Npub del coordinatore copiato negli appunti!',
			'maker.conflict.nostrContact.yourIdentityDescription' => 'Per inviare DM, accedi con la tua chiave privata Neko (nsec) in qualsiasi client Nostr che supporta i messaggi diretti.',
			'maker.conflict.nostrContact.manageNekoKeys' => 'Gestisci Chiavi Neko',
			'maker.success.title' => 'Offerta completata',
			'maker.success.headline' => 'Pagamento confermato!',
			'maker.success.subtitle' => 'Il Taker verrà ora pagato.',
			'maker.success.detailsTitle' => 'Dettagli offerta:',
			'maker.success.duration' => ({required Object time}) => 'L\'offerta ha richiesto ${time}!',
			'taker.waitConfirmation.expiredActions.checkReportStatus' => 'Controlla stato / riprova',
			'taker.waitConfirmation.feedback.chargeReported' => 'Segnalazione di addebito ricevuta. In attesa della risposta del Maker o della conferma automatica.',
			'taker.waitConfirmation.errors.reportingConflictUnconfirmed' => 'Conferma della segnalazione in attesa. La consegna è incerta. Controlla lo stato per riprovare se la segnalazione è ancora necessaria. Se lo stato resta indisponibile, contatta l’assistenza.',
			'taker.roleSelection.button' => ({required Object code}) => 'VENDI codice ${code} per satoshi',
			'taker.progress.step1' => ({required Object code}) => 'Invia ${code}',
			'taker.progress.step2' => ({required Object code}) => 'Conferma ${code}',
			'taker.progress.step3' => 'Ricevi Pagamento',
			'taker.submitBlik.generateInBank' => ({required Object bank}) => 'Genera il codice di prelievo nell\'app ${bank}.',
			'taker.submitBlik.title' => ({required Object code, required Object digits}) => 'Inserisci ${code} a ${digits} cifre',
			'taker.submitBlik.label' => ({required Object code}) => 'Codice ${code}',
			'taker.submitBlik.instruction' => ({required Object code}) => 'Inserisci ${code} prima che scada il tempo...',
			'taker.submitBlik.timeLimit' => ({required Object code, required Object seconds}) => 'Inserisci ${code} entro: ${seconds} s',
			'taker.submitBlik.timeExpired' => ({required Object code}) => 'Il tempo per inserire il codice ${code} è scaduto.',
			'taker.submitBlik.actions.submit' => ({required Object code}) => 'Invia ${code}',
			'taker.submitBlik.feedback.pasted' => ({required Object code}) => 'Codice ${code} incollato.',
			'taker.submitBlik.validation.invalidFormat' => ({required Object code, required Object digits}) => 'Inserisci un codice ${code} valido a ${digits} cifre.',
			'taker.submitBlik.errors.submitting' => ({required Object code, required Object details}) => 'Errore nell\'invio del codice ${code}: ${details}',
			'taker.submitBlik.errors.clipboardInvalid' => ({required Object code, required Object digits}) => 'Gli appunti non contengono un codice ${code} valido a ${digits} cifre.',
			'taker.submitBlik.errors.stateChanged' => 'Errore: Lo stato dell\'offerta è cambiato.',
			'taker.submitBlik.errors.stateNotValid' => 'Errore: Lo stato dell\'offerta non è più valido.',
			'taker.submitBlik.errors.fetchedIdMismatch' => ({required Object fetchedId, required Object initialId}) => 'L\'ID dell\'offerta attiva recuperata (${fetchedId}) non corrisponde all\'ID iniziale (${initialId}). Mismatch di stato?',
			'taker.submitBlik.errors.paymentHashMissing' => 'Hash di pagamento dell\'offerta mancante dopo il recupero.',
			'taker.submitBlik.details.requestedAmount' => ({required Object code}) => 'Importo ${code} richiesto',
			'taker.submitBlik.details.exchangeRate' => 'Tasso di Cambio',
			'taker.submitBlik.details.takerFee' => 'Commissione taker',
			'taker.submitBlik.details.status' => 'Stato',
			'taker.submitBlik.details.youllReceive' => 'Riceverai',
			'taker.criticalCodeDecision.title' => 'Decisione critica',
			'taker.criticalCodeDecision.explanation' => ({required Object code}) => 'Hai già condiviso un codice ${code} con il maker. Continuando potresti sostituire quel codice, terminare la prenotazione e riaprire l\'offerta ad altri taker.',
			'taker.criticalCodeDecision.warningTitle' => 'PUOI PERDERE I TUOI FONDI',
			'taker.criticalCodeDecision.warningBody' => ({required Object code}) => 'Se la banca ha addebitato il pagamento ${code}, NON continuare. Il maker potrebbe aver usato il tuo codice e, dopo questa azione, il coordinatore potrebbe non essere più in grado di garantire il pagamento dei tuoi bitcoin.',
			'taker.criticalCodeDecision.actions.cancel' => 'Torna indietro e controlla la banca',
			'taker.criticalCodeDecision.actions.proceed' => 'NON mi è stato addebitato — continua',
			'taker.conflict.title' => 'Conferma del pagamento in attesa',
			'taker.conflict.headline' => 'In attesa della conferma del Maker',
			_ => null,
		} ?? switch (path) {
			'taker.conflict.body' => ({required Object code}) => 'Hai segnalato che il pagamento ${code} è stato addebitato, ma il Maker ha dichiarato che non è riuscito. Le due segnalazioni sono in conflitto.',
			'taker.conflict.instructions' => 'Il Maker deve ora confermare l\'esito. Se conferma che il pagamento è riuscito, il tuo pagamento proseguirà. Se conferma che non è riuscito, o se il timer scade, l\'offerta passerà a una disputa formale e la chat della disputa diventerà disponibile.',
			'taker.conflict.timeoutLabel' => ({required Object time}) => 'La disputa formale si aprirà automaticamente tra ${time}',
			'taker.conflict.actions.back' => 'Torna alla Home',
			'taker.conflict.feedback.reported' => 'Conflitto di pagamento segnalato. In attesa della conferma del Maker.',
			'taker.conflict.errors.reporting' => ({required Object details}) => 'Errore nella segnalazione del conflitto: ${details}',
			'taker.dispute.headline' => 'Disputa formale aperta',
			'taker.dispute.body' => 'L\'offerta è ora in fase di revisione da parte del coordinatore. Usa la chat della disputa qui sotto per comunicare con il coordinatore e fornire le prove richieste.',
			'twint.shop.scanTitle' => 'Scansiona il QR del negozio',
			'twint.shop.scanInstructions' => 'Scansiona il codice QR di pagamento sul terminale del negozio. L’importo in CHF verrà letto dal codice.',
			'twint.shop.invalidQr' => 'Questo codice QR non è un pagamento in negozio in CHF supportato. Scansiona il codice QR di pagamento sul terminale.',
			'twint.shop.amountMismatch' => 'Questo codice QR ha un importo diverso. Richiedi un nuovo codice QR con l’importo originale del pagamento.',
			'twint.shop.cameraFailed' => 'Fotocamera non disponibile. Consenti l’accesso alla fotocamera nelle impostazioni del dispositivo o del browser, poi riprova.',
			'twint.shop.importImage' => 'Importa immagine QR',
			'twint.shop.imageFailed' => 'Impossibile leggere un QR di negozio CHF supportato da questa immagine. Scegli un’altra immagine.',
			'twint.shop.scanned' => 'QR del negozio scansionato. Controlla l’importo in CHF prima di finanziare l’offerta.',
			'twint.shop.rescan' => 'Scansiona un altro codice QR',
			'twint.shop.coordinatorUnsupported' => 'Questo coordinatore non supporta i pagamenti QR in negozio. Scegli un coordinatore che li supporti.',
			'twint.shop.loadingFailed' => 'Impossibile caricare il codice QR di pagamento. Riprova.',
			'twint.shop.replacementInstructions' => 'Scansiona un nuovo codice QR del negozio con lo stesso importo in CHF dell’offerta finanziata.',
			'twint.shop.replacementScanned' => 'Il QR sostitutivo corrisponde all’importo finanziato.',
			'twint.shop.qrLabel' => 'Codice QR di pagamento TWINT',
			'twint.shop.payInstructions' => 'Scansiona questo codice QR con TWINT oppure salva l’immagine e importala dalla tua galleria in TWINT. Controlla l’esercente e l’importo prima di pagare.',
			'twint.shop.saveImage' => 'Salva il QR nelle foto',
			'twint.shop.downloadImage' => 'Scarica l’immagine QR',
			'twint.shop.saving' => 'Salvataggio dell’immagine QR…',
			'twint.shop.saved' => 'Immagine QR salvata. Apri TWINT e importala dalla tua galleria.',
			'twint.shop.downloadStarted' => 'Download dell’immagine QR avviato. Salvala nelle tue foto per importarla in TWINT.',
			'twint.shop.saveFailed' => 'Impossibile salvare l’immagine QR. Controlla le autorizzazioni per le foto e lo spazio di archiviazione disponibile, poi riprova.',
			'twint.shop.expired' => 'Questo codice QR è scaduto. Non pagarlo e non usare un’immagine salvata in precedenza.',
			'twint.scanner.title' => ({required Object code}) => 'Scansiona codice ${code}',
			'twint.scanner.importImage' => 'Importa schermata',
			'twint.scanner.status.align' => ({required Object code}) => 'Allinea il QR ${code} e il testo dell\'importo all\'interno dell\'inquadratura.',
			'twint.scanner.status.notRecognized' => ({required Object code}) => 'Codice ${code} non ancora riconosciuto. Tieni in vista il QR e l\'importo, oppure compila manualmente il modulo.',
			'twint.scanner.status.amountFailed' => 'La scansione della fotocamera non è riuscita a estrarre l\'importo. Puoi comunque usare il risultato del QR e correggere i campi manualmente.',
			'twint.scanner.status.imageFailed' => 'Impossibile trovare un codice TWINT o importo CHF in questa schermata. Scegli un’altra immagine.',
			'twint.flow.progress.step1' => '1. Crea offerta',
			'twint.flow.progress.step2' => '2. Attendi taker',
			'twint.flow.progress.step3' => '3. Conferma',
			'twint.flow.takerProgress.step1' => ({required Object code}) => '1. Paga ${code}',
			'twint.flow.takerProgress.step2' => '2. Ricevi sats',
			'twint.flow.makerWait.takerPaying' => 'Il taker sta pagando',
			'twint.flow.makerWait.yourCode' => ({required Object code}) => 'Il tuo codice ${code}',
			'twint.flow.makerWait.offerExpires' => ({required Object code}) => '${code} scade',
			'twint.flow.makerWait.autoExpires' => 'Scade automaticamente',
			'twint.flow.makerWait.codeExpiresIn' => ({required Object code}) => '${code} scadrà tra...',
			'twint.flow.makerWait.cancelOffer' => 'Annulla offerta',
			'twint.flow.makerWait.reservedInfo' => ({required Object code}) => 'Un taker ha riservato la tua offerta e sta pagando il tuo codice ${code} nella sua app bancaria. Quando il pagamento arriva al tuo esercente, confermalo qui sotto.',
			'twint.flow.makerWait.confirmReceived' => 'Conferma pagamento ricevuto',
			'twint.flow.makerWait.confirmDialog.title' => 'Confermare il pagamento ricevuto?',
			'twint.flow.makerWait.confirmDialog.content' => ({required Object code}) => 'Conferma solo se sei ASSOLUTAMENTE sicuro che il pagamento ${code} sia stato ricevuto con successo dal tuo esercente.\n\nLa conferma regola la hold invoice Lightning e invia immediatamente i sats al taker — non può essere annullata.',
			'twint.flow.makerWait.confirmDialog.cancel' => 'Annulla',
			'twint.flow.makerWait.confirmDialog.confirmButton' => 'Sì, pagamento ricevuto',
			'twint.flow.makerExpired.title' => ({required Object code}) => '${code} probabilmente scaduto',
			'twint.flow.makerExpired.warning' => ({required Object code}) => 'Il codice ${code} è probabilmente scaduto — ma il taker potrebbe comunque essere riuscito a pagarlo. Controlla il tuo esercente: hai il tempo indicato sotto per confermare il pagamento.',
			'twint.flow.makerExpired.timerCaption' => 'Tempo per confermare',
			'twint.flow.makerExpired.disputeHint' => 'Puoi anche lasciar scadere il timer. Se il taker dichiara di aver pagato, si apre un conflitto/disputa in cui entrambe le parti dovranno fornire prove al coordinatore per risolvere il problema.',
			'twint.flow.makerVerify.title' => 'Hai ricevuto il pagamento?',
			'twint.flow.makerVerify.body' => ({required Object amount, required Object code}) => 'Il taker segnala di aver pagato ${amount} al tuo codice ${code}.',
			'twint.flow.makerVerify.hint' => 'Controlla lo stato del pagamento con il tuo esercente (terminale del negozio o transazione online). In caso di dubbi, aspetta e ricontrolla più tardi prima di decidere.',
			'twint.flow.makerVerify.autoConfirms' => 'Tempo rimasto per rispondere',
			'twint.flow.makerVerify.confirmReceived' => 'Conferma ricezione',
			'twint.flow.makerVerify.openDispute' => 'Apri disputa',
			'twint.flow.makerRecode.title' => 'Offerta scaduta',
			'twint.flow.makerRecode.body' => ({required Object code}) => 'Nessun taker ha completato lo scambio. Inserisci un nuovo codice ${code} per ripubblicare questa offerta, oppure annullala.',
			'twint.flow.makerRecode.scanCardTitle' => ({required Object code}) => 'Scansiona il nuovo QR ${code}',
			'twint.flow.makerRecode.scanCardBody' => 'Punta la fotocamera sulla schermata di pagamento. L\'app precompilerà il nuovo codice — l\'importo resta invariato.',
			'twint.flow.makerRecode.fieldLabel' => ({required Object code}) => 'Nuovo codice ${code}',
			'twint.flow.makerRecode.autoCancels' => 'Annulla automaticamente',
			'twint.flow.makerRecode.relist' => 'Ripubblica con un nuovo codice',
			'twint.flow.makerRecode.cancelOffer' => 'Annulla offerta',
			'twint.flow.takerPay.title' => ({required Object code}) => 'Paga con ${code}',
			'twint.flow.takerPay.body' => ({required Object code, required Object amount}) => 'Apri la tua app ${code} e paga ${amount} usando:',
			'twint.flow.takerPay.codeExpires' => 'Il codice scade',
			'twint.flow.takerPay.paid' => 'Ho pagato',
			'twint.flow.takerPay.cancel' => 'Annulla',
			'twint.flow.takerWait.title' => 'In attesa del maker',
			'twint.flow.takerWait.body' => ({required Object code}) => 'Il maker sta verificando se il tuo pagamento ${code} è arrivato al suo esercente. Deve confermare la ricezione o aprire una disputa.',
			'twint.flow.takerWait.info' => 'Se il maker non intraprende alcuna azione prima che il timer scada, il pagamento si conferma automaticamente e riceverai i tuoi sats.',
			'twint.flow.takerWait.autoConfirms' => 'Conferma automatica',
			'twint.flow.takerWait.makerAnswers' => 'Tempo rimasto al maker per rispondere',
			'twint.flow.takerWait.infoDeposit' => 'Se il maker non risponde prima che il timer scada, il coordinatore verifica il pagamento e decide. Conservane uno screenshot.',
			'twint.flow.takerExpired.title' => ({required Object code}) => '${code} probabilmente scaduto',
			'twint.flow.takerExpired.warning' => ({required Object code}) => 'Il codice ${code} è probabilmente scaduto. Ora devi prendere una decisione importante — scegli con attenzione.',
			'twint.flow.takerExpired.optionPaid' => ({required Object code}) => 'Se HAI pagato il codice ${code} nella tua app bancaria, segnalo come pagato. Questo ti impegna a tale dichiarazione: il maker dovrà confermare per sbloccare i bitcoin, oppure aprire una disputa in cui entrambe le parti forniranno prove al coordinatore.',
			'twint.flow.takerExpired.optionCancel' => 'Se NON hai pagato, annulla la prenotazione. È irreversibile — se il pagamento è in realtà andato a buon fine, il coordinatore non potrà più garantirti i sats.',
			'twint.flow.takerExpired.noDecision' => ({required Object code}) => 'Se non prendi alcuna decisione prima della scadenza del timer, il coordinatore presumerà che tu NON abbia pagato il codice ${code}. Il maker potrà quindi annullare l\'offerta — annullando la hold invoice — dopo di che il coordinatore non potrà più liquidarti i sats, anche se hai pagato.',
			'twint.flow.takerExpired.timerCaption' => 'Tempo per decidere',
			'twint.flow.takerExpired.markPaid' => ({required Object code}) => 'Ho pagato il codice ${code}',
			'twint.flow.takerExpired.cancel' => 'Annulla prenotazione',
			'twint.flow.takerExpired.markPaidDialog.title' => 'Confermi di aver pagato?',
			'twint.flow.takerExpired.markPaidDialog.content' => ({required Object code}) => 'Continua solo se sei sicuro che il pagamento ${code} sia stato addebitato nella tua app bancaria.\n\nAl maker verrà chiesto di confermare la ricezione per sbloccare i bitcoin. Se la nega, si apre una disputa ed entrambe le parti dovranno fornire prove al coordinatore.',
			'twint.flow.takerExpired.markPaidDialog.cancel' => 'Indietro',
			'twint.flow.takerExpired.markPaidDialog.confirmButton' => 'Sì, ho pagato',
			'twint.flow.takerExpired.cancelDialog.title' => 'Annullare la prenotazione?',
			'twint.flow.takerExpired.cancelDialog.content' => ({required Object code}) => 'Annulla solo se NON hai pagato il codice ${code}.\n\nNon può essere annullato: se il pagamento è in realtà andato a buon fine, il coordinatore NON potrà garantire che tu riceva i sats.',
			'twint.flow.takerExpired.cancelDialog.cancel' => 'Indietro',
			'twint.flow.takerExpired.cancelDialog.confirmButton' => 'Sì, annulla',
			'twint.waitConfirmation.title' => 'In attesa del Maker',
			'twint.waitConfirmation.statusLabel' => ({required Object status}) => 'Stato offerta: ${status}',
			'twint.waitConfirmation.waitingMaker' => ({required Object seconds}) => 'In attesa della conferma del Maker: ${seconds} s',
			'twint.waitConfirmation.waitingMakerConfirmation' => ({required Object code, required Object seconds}) => 'In attesa che il Maker confermi che il ${code} è corretto. Tempo rimanente: ${seconds}s',
			'twint.waitConfirmation.importantNotice' => ({required Object code, required Object amount, required Object currency}) => 'MOLTO IMPORTANTE: Assicurati di accettare solo la conferma ${code} per ${amount} ${currency}',
			'twint.waitConfirmation.importantBlikAmountConfirmation' => ({required Object code, required Object amount, required Object currency}) => 'MOLTO IMPORTANTE: Nella tua app bancaria, assicurati di confermare un pagamento ${code} per esattamente ${amount} ${currency}.',
			'twint.waitConfirmation.instructions' => ({required Object minutes, required Object code}) => 'Il maker deve ora inserirlo nel terminale di pagamento entro ${minutes} minuti. Dovrai poi accettare il codice ${code} nella tua app bancaria.',
			'twint.waitConfirmation.instructionsNoConfirm' => ({required Object code, required Object minutes}) => 'Il maker deve ora inserire il tuo codice ${code} allo sportello ATM entro ${minutes} minuti.',
			'twint.waitConfirmation.categoryReminder.atm' => 'Promemoria offerta ATM: la tua banca potrebbe ancora chiederti di approvare una commissione ATM extra oltre all\'importo principale.',
			'twint.waitConfirmation.categoryReminder.ecommerce' => 'Promemoria ordine online: se il commerciante invia un rimborso automatico al tuo conto bancario, contatta il coordinatore e restituiscilo.',
			'twint.waitConfirmation.waitingForMakerToReceive' => ({required Object code}) => 'In attesa che il maker riceva il tuo codice ${code}...',
			'twint.waitConfirmation.makerReceivedBlik' => ({required Object code}) => 'Il maker ha ricevuto il tuo codice ${code}.',
			'twint.waitConfirmation.timerExpiredMessage' => ({required Object code, required Object minutes}) => 'Il tempo di scadenza ${code} di ${minutes} minuti è passato. In attesa che il maker confermi o contrassegni il codice come non valido.',
			'twint.waitConfirmation.timerExpiredActions' => ({required Object code, required Object minutes}) => 'Il tempo di scadenza ${code} di ${minutes} minuti è passato ma il maker non ha ricevuto il codice ${code}. Puoi rinviare un nuovo codice ${code} o annullare.',
			'twint.waitConfirmation.resendBlikButton' => ({required Object code}) => 'Rinvia Nuovo Codice ${code}',
			'twint.waitConfirmation.navigatedHome' => 'Tornato alla home.',
			'twint.waitConfirmation.expiredTitle' => ({required Object code}) => 'Codice ${code} Scaduto',
			'twint.waitConfirmation.expiredWarning' => ({required Object code}) => 'Il maker non ha ricevuto il codice ${code} quindi non ha potuto utilizzarlo.',
			'twint.waitConfirmation.expiredRelistCountdownLabel' => 'La prenotazione termina tra',
			'twint.waitConfirmation.expiredSentWarning' => 'Il maker non ha ancora confermato il pagamento. Cosa vuoi fare?',
			'twint.waitConfirmation.expiredInstruction1' => ({required Object code}) => 'Se vuoi riprovare con un nuovo codice ${code}, rinnova la prenotazione.',
			'twint.waitConfirmation.expiredInstruction2' => 'Se non vuoi più completare questa transazione, annulla la prenotazione.',
			'twint.waitConfirmation.expiredInstruction3' => ({required Object code}) => 'Se il pagamento ${code} è stato addebitato sul tuo conto bancario, non preoccuparti, i bitcoin sono ancora al sicuro presso il coordinatore.',
			'twint.waitConfirmation.takerCharged.title' => ({required Object code}) => 'Hai segnalato che il ${code} è stato addebitato',
			'twint.waitConfirmation.takerCharged.message' => ({required Object minutes}) => 'Il maker ha ${minutes} minuti per confermare il pagamento o contestarlo. Se non fa nulla, il pagamento verrà confermato automaticamente e riceverai i bitcoin.',
			'twint.waitConfirmation.expiredActions.reportConflict' => ({required Object code}) => 'Il ${code} è stato addebitato sul mio conto bancario',
			'twint.waitConfirmation.expiredActions.renewReservation' => ({required Object code}) => 'Riprova con un nuovo codice ${code}',
			'twint.waitConfirmation.expiredActions.cancelReservation' => 'Annulla prenotazione',
			'twint.waitConfirmation.feedback.makerConfirmed' => 'Il Maker ha confermato il pagamento.',
			'twint.waitConfirmation.feedback.paymentSuccessful' => 'Pagamento riuscito! Riceverai i fondi a breve.',
			'twint.waitConfirmation.feedback.conflictReported' => 'Conflitto segnalato. Il coordinatore esaminerà la situazione.',
			'twint.waitConfirmation.errors.invalidOfferStateReceived' => 'Ricevuta un\'offerta con stato non valido per questa schermata. Ripristino in corso.',
			'twint.waitConfirmation.errors.reportingConflict' => ({required Object details}) => 'Errore nella segnalazione del conflitto: ${details}',
			'twint.paymentProcess.title' => 'Processo di Pagamento',
			'twint.paymentProcess.waitingForOfferUpdate' => 'In attesa dell\'aggiornamento dello stato dell\'offerta...',
			'twint.paymentProcess.states.preparing' => 'Preparazione invio pagamento...',
			'twint.paymentProcess.states.sending' => 'Invio pagamento...',
			'twint.paymentProcess.states.received' => 'Pagamento ricevuto!',
			'twint.paymentProcess.states.failed' => 'Pagamento fallito',
			'twint.paymentProcess.states.waitingUpdate' => 'In attesa dell\'aggiornamento dell\'offerta...',
			'twint.paymentProcess.steps.makerConfirmedBlik' => ({required Object code}) => 'Il Maker ha confermato il pagamento ${code}',
			'twint.paymentProcess.steps.makerInvoiceSettled' => 'Fattura hold del Maker saldata',
			'twint.paymentProcess.steps.takerInvoicePaid' => 'Pagamento della tua fattura Lightning',
			'twint.paymentProcess.steps.takerPaymentFailed' => 'Pagamento alla tua fattura fallito',
			'twint.paymentProcess.errors.sending' => ({required Object details}) => 'Errore nell\'invio del pagamento: ${details}',
			'twint.paymentProcess.errors.notConfirmed' => 'Offerta non confermata dal Maker.',
			'twint.paymentProcess.errors.expired' => 'Offerta scaduta.',
			'twint.paymentProcess.errors.cancelled' => 'Offerta annullata.',
			'twint.paymentProcess.errors.paymentFailed' => 'Pagamento dell\'offerta fallito.',
			'twint.paymentProcess.errors.unknown' => 'Errore offerta sconosciuto.',
			'twint.paymentProcess.errors.takerPaymentFailed' => 'Il pagamento alla tua fattura Lightning è fallito.',
			'twint.paymentProcess.errors.noPublicKey' => 'Errore: Impossibile recuperare la tua chiave pubblica.',
			'twint.paymentProcess.errors.loadingPublicKey' => 'Errore nel caricamento dei tuoi dati',
			'twint.paymentProcess.errors.missingPaymentHash' => 'Errore: Dettagli di pagamento mancanti.',
			'twint.paymentProcess.loading.publicKey' => 'Caricamento dei tuoi dati...',
			'twint.paymentProcess.actions.goToFailureDetails' => 'Riprova con nuova fattura',
			'twint.paymentFailed.title' => 'Pagamento Fallito',
			'twint.paymentFailed.instructions' => ({required Object netAmount}) => 'Fornisci una nuova fattura Lightning per ${netAmount}',
			'twint.paymentFailed.form.newInvoiceLabel' => 'Nuova fattura Lightning',
			'twint.paymentFailed.form.newInvoiceHint' => 'Inserisci la tua fattura BOLT11',
			'twint.paymentFailed.actions.retryPayment' => 'Invia Nuova Fattura',
			'twint.paymentFailed.errors.enterValidInvoice' => 'Inserisci una fattura valida',
			'twint.paymentFailed.errors.updatingInvoice' => ({required Object details}) => 'Errore nell\'aggiornamento della fattura: ${details}',
			'twint.paymentFailed.errors.paymentRetryFailed' => 'Nuovo tentativo di pagamento fallito. Controlla la fattura o riprova più tardi.',
			'twint.paymentFailed.errors.takerPublicKeyNotFound' => 'Chiave pubblica del taker non trovata.',
			'twint.paymentFailed.errors.generateFailed' => ({required Object details}) => 'Impossibile generare la fattura: ${details}',
			'twint.paymentFailed.walletSection.title' => 'Genera fattura dal portafoglio',
			'twint.paymentFailed.walletSection.defaultLabel' => 'predefinito',
			'twint.paymentFailed.walletSection.tapToGenerate' => ({required Object amountSats}) => 'Tocca per generare la fattura per ${amountSats}',
			'twint.paymentFailed.loading.processingPayment' => 'Elaborazione del nuovo tentativo di pagamento...',
			'twint.paymentFailed.success.title' => 'Pagamento Riuscito',
			'twint.paymentFailed.success.message' => 'Il tuo pagamento è stato elaborato con successo.',
			'twint.paymentSuccess.title' => 'Pagamento Riuscito',
			'twint.paymentSuccess.message' => 'Il tuo pagamento è stato elaborato con successo.',
			'twint.paymentSuccess.actions.goHome' => 'Vai alla home',
			'twint.invalidBlik.title' => ({required Object code}) => 'Codice ${code} Non Valido',
			'twint.invalidBlik.message' => ({required Object code}) => 'Il Maker ha Rifiutato il Codice ${code}',
			'twint.invalidBlik.explanation' => ({required Object code}) => 'Il maker dell\'offerta ha indicato che il codice ${code} fornito non era valido o non ha funzionato.\n\nCosa vuoi fare?',
			'twint.invalidBlik.werentCharged' => 'Se NON ti è stato addebitato:',
			'twint.invalidBlik.wereCharged' => 'Se ti è stato addebitato:',
			'twint.invalidBlik.actions.retry' => ({required Object code}) => 'Invia nuovo codice ${code}',
			'twint.invalidBlik.actions.cancelReservation' => 'Annulla Transazione',
			'twint.invalidBlik.actions.reportConflict' => 'Avvia Disputa',
			'twint.invalidBlik.actions.returnHome' => 'Torna alla home',
			'twint.invalidBlik.confirmDialog.title' => 'Sei sicuro?',
			'twint.invalidBlik.confirmDialog.content' => 'Una volta toccato, non si può tornare indietro.\n\nSe l\'importo è STATO effettivamente addebitato dal tuo conto bancario, il coordinatore NON potrà garantirti la ricezione dei bitcoin e potresti perdere i tuoi fondi.\n\nSe non sei sicuro, è meglio attendere un po\' e verificare di NON essere stato addebitato prima di continuare.',
			'twint.invalidBlik.confirmDialog.actions.proceed' => 'Sono sicuro, continua',
			'twint.invalidBlik.confirmDialog.actions.cancel' => 'Annulla',
			'twint.invalidBlik.disputeConfirmDialog.title' => 'Aprire una disputa?',
			'twint.invalidBlik.disputeConfirmDialog.content' => 'Apri una disputa solo se l\'importo È STATO addebitato dal tuo conto bancario.\n\nIl coordinatore esaminerà manualmente il tuo caso, il che richiede tempo. Dovrai fornire una prova di pagamento.',
			'twint.invalidBlik.disputeConfirmDialog.actions.proceed' => 'Sì, sono stato addebitato',
			'twint.invalidBlik.disputeConfirmDialog.actions.cancel' => 'Annulla',
			'twint.invalidBlik.feedback.conflictReportedSuccess' => 'Conflitto segnalato. Il coordinatore lo esaminerà.',
			'twint.invalidBlik.errors.reservationFailed' => 'Impossibile riservare nuovamente l\'offerta',
			'twint.invalidBlik.errors.conflictReport' => ({required Object details}) => 'Errore nella segnalazione del conflitto: ${details}',
			'twint.conflict.title' => 'Conflitto Offerta',
			'twint.conflict.headline' => 'Conflitto Offerta Segnalato',
			'twint.conflict.body' => ({required Object code}) => 'Il Maker ha contrassegnato il codice ${code} come non valido, ma tu hai segnalato un conflitto, indicando che ritieni il pagamento andato a buon fine.',
			'twint.conflict.instructions' => 'Attendi che il coordinatore esamini la situazione. Potrebbero esserti richiesti ulteriori dettagli. Controlla più tardi o contatta l\'assistenza se necessario.',
			'twint.conflict.actions.back' => 'Torna alla Home',
			'twint.conflict.feedback.reported' => 'Conflitto segnalato. Il coordinatore esaminerà.',
			'twint.conflict.errors.reporting' => ({required Object details}) => 'Errore nella segnalazione del conflitto: ${details}',
			'twint.conflict.nostrContact.title' => 'Contatta il Coordinatore su Nostr',
			'twint.conflict.nostrContact.description' => 'Puoi inviare un DM al coordinatore direttamente per assistenza con questa disputa.',
			'twint.conflict.nostrContact.copyNpub' => 'Copia npub',
			'twint.conflict.nostrContact.openProfile' => 'Visualizza Profilo',
			'twint.conflict.nostrContact.npubCopied' => 'Npub del coordinatore copiato negli appunti!',
			'twint.conflict.nostrContact.yourIdentityDescription' => 'Per inviare DM, accedi con la tua chiave privata Neko (nsec) in qualsiasi client Nostr che supporta i messaggi diretti.',
			'twint.conflict.nostrContact.manageNekoKeys' => 'Gestisci Chiavi Neko',
			'blik.instructions.taker' => ({required Object code}) => 'Una volta che il Maker inserisce il codice ${code}, dovrai confermare il pagamento nella tua app bancaria. Assicurati che l\'importo sia corretto prima di confermare.',
			'home.notifications.title' => 'Ricevi notifiche sulle nuove offerte tramite:',
			'home.notifications.telegram' => 'Telegram',
			'home.notifications.simplex' => 'SimpleX',
			'home.notifications.matrix' => 'Matrix',
			'home.notifications.signal' => 'Signal',
			'home.notifications.channelAllBanks' => '(tutte le banche)',
			'home.notifications.channelForBankPrefix' => '(solo offerte per ',
			'home.notifications.channelForBankSuffix' => ')',
			'home.notifications.scopeAllBanks' => 'Tutte le banche',
			'home.notifications.scopeBankOnly' => ({required Object bank}) => 'Solo ${bank}',
			'home.statistics.title' => 'Offerte Completate',
			'home.statistics.lifetimeCompact' => ({required Object count, required Object code, required Object avgBlikTime, required Object avgPaidTime}) => 'Totale: ${count} transazioni\nAttesa media per ${code}: ${avgBlikTime}\nTempo medio completamento: ${avgPaidTime}',
			'home.statistics.last7DaysCompact' => ({required Object count, required Object code, required Object avgBlikTime, required Object avgPaidTime}) => 'Ultimi 7g: ${count} transazioni\nAttesa media per ${code}: ${avgBlikTime}\nTempo medio completamento: ${avgPaidTime}',
			'home.statistics.last7DaysSingleLine' => ({required Object count, required Object avgReservationTime, required Object avgPaidTime}) => 'Ultimi 7g: ${count} offerte  |  Media prenot.: ${avgReservationTime}  |  Media Pagato: ${avgPaidTime}',
			'home.statistics.errors.loading' => ({required Object error}) => 'Errore nel caricamento delle statistiche: ${error}',
			'onboarding.title' => 'Scegli il tuo mercato',
			'onboarding.subtitle' => 'Seleziona il paese e il sistema di pagamento che userai. Puoi cambiarlo in qualsiasi momento nelle Impostazioni.',
			'nekoInfo.title' => 'Cos\'è un Neko?',
			'nekoInfo.description' => ({required Object app}) => 'Il tuo Neko è la tua identità per usare ${app}. È composto da una chiave privata e pubblica per garantire una comunicazione crittograficamente sicura con il coordinatore.\n\nPer garantire maggiore anonimato, si consiglia di usare un nuovo Neko per ogni offerta.\n\n⚠️ IMPORTANTE: La tua chiave privata è memorizzata solo sul tuo dispositivo (lato client). È fondamentale fare il backup della tua chiave privata, poiché perderla potrebbe impedirti di risolvere dispute e recuperare i tuoi fondi.',
			'nekoInfo.backupWarning' => 'Ricorda di fare il backup del tuo Neko',
			'generateNewKey.title' => 'Nuovo',
			'generateNewKey.description' => 'Sei sicuro di voler generare un nuovo Neko? Quello attuale andrà perso per sempre se non ne hai fatto il backup.',
			'generateNewKey.buttons.generate' => 'Genera',
			'generateNewKey.errors.activeOffer' => 'Non puoi generare un nuovo Neko mentre hai un\'offerta attiva.',
			'generateNewKey.errors.failed' => 'Impossibile generare un nuovo Neko',
			'generateNewKey.feedback.success' => 'Nuovo Neko generato con successo!',
			'generateNewKey.tooltips.generate' => 'Genera Nuovo Neko',
			'backup.title' => 'Backup',
			'backup.description' => 'Questa è la tua chiave privata. Protegge la comunicazione con il coordinatore. Non rivelarla mai a nessuno. Fai il backup in un luogo sicuro per prevenire problemi durante le dispute.',
			'backup.feedback.copied' => 'Chiave privata copiata negli appunti!',
			'backup.tooltips.backup' => 'Backup Neko',
			'restore.title' => 'Ripristina',
			'restore.labels.privateKey' => 'Chiave Privata',
			'restore.buttons.restore' => 'Ripristina',
			'restore.errors.invalidKey' => 'Deve essere una stringa esadecimale di 64 caratteri.',
			'restore.errors.failed' => 'Ripristino fallito',
			'restore.feedback.success' => 'Neko ripristinato con successo! L\'app verrà riavviata.',
			'restore.tooltips.restore' => 'Ripristina Neko',
			'system.loadingPublicKey' => 'Caricamento della tua chiave pubblica...',
			'system.errors.generic' => 'Si è verificato un errore imprevisto. Riprova.',
			'system.errors.loadingTimeoutConfig' => 'Errore nel caricamento della configurazione timeout.',
			'system.errors.loadingCoordinatorConfig' => 'Errore nel caricamento della configurazione del coordinatore. Riprova.',
			'system.errors.noPublicKey' => 'La tua chiave pubblica non è disponibile. Impossibile procedere.',
			'system.errors.internalOfferIncomplete' => 'Errore interno: I dettagli dell\'offerta sono incompleti. Riprova.',
			'system.errors.loadingPublicKey' => 'Errore nel caricamento della tua chiave pubblica. Riavvia l\'app.',
			'system.blik.copied' => ({required Object code}) => 'Codice ${code} copiato negli appunti',
			'myOffers.title' => 'Le mie offerte',
			'myOffers.empty' => 'Nessuna offerta.',
			'myOffers.unknownCoordinator' => 'Coordinatore sconosciuto',
			'myOffers.menuLabel' => 'Le mie offerte',
			'myOffers.filter.all' => 'Tutte',
			'myOffers.filter.active' => 'Attive',
			'myOffers.filter.completed' => 'Completate',
			'myOffers.filter.failed' => 'Fallite',
			'myOffers.details.title' => 'Dettagli offerta',
			'myOffers.details.notFound' => 'Offerta non trovata.',
			'myOffers.details.amount' => 'Importo',
			'myOffers.details.fees' => 'Commissioni',
			'myOffers.details.sats' => 'Satoshi',
			'myOffers.details.maker' => 'Maker',
			'myOffers.details.taker' => 'Taker',
			'myOffers.details.yourFee' => 'La tua commissione',
			'myOffers.details.makerFee' => 'Commissione maker',
			'myOffers.details.takerFee' => 'Commissione taker',
			'myOffers.details.coordinator' => 'Coordinatore',
			'myOffers.details.createdAt' => 'Creata',
			'myOffers.details.reservedAt' => 'Prenotata',
			'myOffers.details.blikReceivedAt' => ({required Object code}) => '${code} inviato',
			'myOffers.details.makerConfirmedAt' => 'Confermata',
			'myOffers.details.settledAt' => 'Liquidata',
			'myOffers.details.takerPaidAt' => 'Taker pagato',
			'myOffers.details.id' => 'ID offerta',
			'myOffers.details.paymentHash' => 'Hash pagamento',
			'myOffers.details.holdInvoice' => 'Hold Invoice',
			'myOffers.details.continueActiveOffer' => 'Continua offerta attiva',
			'myOffers.details.after' => ({required Object duration}) => 'dopo ${duration}',
			'landing.mainTitle' => ({required Object code}) => 'Il tuo ponte ${code} ⇄ bitcoin',
			'landing.subtitle' => ({required Object code}) => 'Paga o vendi il tuo ${code} con bitcoin',
			'landing.partnership' => 'partnership',
			'landing.actions.payBlik' => ({required Object code}) => 'Paga ${code}',
			'landing.actions.payBlikSubtitle' => 'con bitcoin',
			'landing.actions.sellBlik' => 'Compra bitcoin',
			'landing.actions.sellBlikSubtitle' => ({required Object code}) => 'con ${code}',
			'landing.actions.howItWorks' => 'Come funziona?',
			'faq.screenTitle' => 'FAQ',
			'faq.tooltip' => 'FAQ',
			'settings.title' => 'Impostazioni',
			'settings.coordinatorConsole.title' => 'Console del coordinatore',
			'settings.coordinatorConsole.subtitle' => 'Gestisci le dispute con un firmatario coordinatore',
			'settings.coordinatorConsole.signInTitle' => 'Accedi come coordinatore',
			'settings.coordinatorConsole.signInDescription' => 'Usa la chiave Nostr che identifica il coordinatore per esaminare e risolvere le dispute.',
			'settings.coordinatorConsole.separateIdentityNote' => 'Il firmatario del coordinatore usa una sessione NDK separata e non sostituisce mai l\'identità di trading Neko.',
			'settings.coordinatorConsole.loginWithSignerApp' => 'Accedi con l\'app di firma',
			'settings.coordinatorConsole.loginWithExtension' => 'Accedi con l\'estensione del browser',
			'settings.coordinatorConsole.loginWithNsec' => 'Accedi con nsec',
			'settings.coordinatorConsole.nsecDialogTitle' => 'Chiave privata del coordinatore',
			'settings.coordinatorConsole.nsecFieldLabel' => 'Chiave privata',
			'settings.coordinatorConsole.nsecSecurityNote' => 'La chiave privata viene archiviata in modo sicuro su questo dispositivo ed è usata solo dalla sessione separata del coordinatore.',
			'settings.coordinatorConsole.unsupportedPlatform' => 'L\'accesso del coordinatore è attualmente disponibile su Android, Linux e web.',
			'settings.coordinatorConsole.loginFailed' => 'Accesso del coordinatore non riuscito',
			'settings.coordinatorConsole.accountsTitle' => 'Account coordinatore',
			'settings.coordinatorConsole.savedAccounts' => 'Account coordinatore salvati',
			'settings.coordinatorConsole.addAccount' => 'Aggiungi account coordinatore',
			'settings.coordinatorConsole.removeAccount' => 'Rimuovi account coordinatore',
			'settings.offerCreation.title' => 'Creazione offerte',
			'settings.offerCreation.defaultCategory' => 'Categoria predefinita',
			'settings.offerCreation.defaultBank' => 'Banca predefinita',
			'settings.offerCreation.defaultBankNone' => 'Nessuna (scegli per offerta)',
			'settings.offerCreation.preferredCoordinator' => 'Coordinatore preferito',
			'settings.offerCreation.automaticCoordinator' => 'Più affidabile',
			'settings.offerCreation.automaticCoordinatorDescription' => 'Sceglie il coordinatore con la migliore reputazione, combinando le tue offerte completate e l\'attività complessiva della rete.',
			'settings.offerCreation.cheapestCoordinator' => 'Più economico',
			'settings.offerCreation.cheapestCoordinatorDescription' => 'Sceglie il coordinatore disponibile con la commissione del venditore più bassa per ogni offerta.',
			'settings.offerCreation.enablePremium' => 'Abilita premio di prezzo',
			'settings.offerCreation.enablePremiumDescription' => 'Mostra il cursore del premio durante la creazione delle offerte maker.',
			'settings.offerCreation.defaultPremium' => 'Premio predefinito',
			'settings.offerCreation.defaultDiscount' => 'Sconto predefinito',
			'settings.offerCreation.defaultPremiumDisabled' => 'Abilita il premio di prezzo per impostare un premio predefinito.',
			'settings.offerCreation.premiumPerCoordinatorNote' => 'Ogni coordinatore imposta il proprio premio massimo, quindi il tuo valore predefinito è limitato dal coordinatore usato per un\'offerta.',
			'settings.offerCreation.categoryOptions.shop' => 'Negozio, caffè o ristorante',
			'settings.offerCreation.categoryOptions.atm' => 'Prelievo ATM',
			'settings.offerCreation.categoryOptions.online' => 'Servizio/prodotto online',
			'settings.offerCreation.dialogs.selectCategory' => 'Seleziona la categoria predefinita',
			'settings.offerCreation.dialogs.selectBank' => 'Seleziona la banca predefinita',
			'settings.offerCreation.dialogs.selectCoordinator' => 'Seleziona il coordinatore preferito',
			'settings.offerCreation.dialogs.premiumHint' => 'Inserisci una percentuale come 1.5. I valori vengono arrotondati a passi di 0.5%.',
			'settings.offerCreation.dialogs.premiumHelper' => 'Applicato quando il premio di prezzo è abilitato e limitato al massimo del coordinatore selezionato.',
			'settings.display.title' => 'Aspetto',
			'settings.display.bitcoinUnit' => 'Unità bitcoin',
			'settings.display.bitcoinUnitDescription' => 'Scegli come mostrare gli importi bitcoin in tutta l\'app.',
			'settings.display.unitOptions.sats' => 'sat',
			'settings.display.unitOptions.bitcoin' => '₿ (BIP-177)',
			'settings.paymentSystem.title' => 'Paese / Sistema di pagamento',
			'settings.paymentSystem.subtitle' => 'Scegli il sistema di pagamento del tuo paese.',
			'settings.paymentSystem.dialogTitle' => 'Seleziona il sistema di pagamento',
			'settings.paymentSystem.countries.PL' => 'Polonia',
			'settings.paymentSystem.countries.PT' => 'Portogallo',
			'settings.paymentSystem.countries.CH' => 'Svizzera',
			'settings.paymentSystem.countries.SK' => 'Slovacchia',
			'notificationSettings.title' => 'Notifiche',
			'notificationSettings.androidOnly' => 'Le notifiche in background sono attualmente supportate solo su Android.',
			'notificationSettings.newOfferAlerts.label' => 'Avvisi nuove offerte',
			'notificationSettings.newOfferAlerts.description' => ({required Object app}) => 'Se abilitato, ${app} ti notificherà delle nuove offerte disponibili da accettare dai tuoi coordinatori abilitati mentre l\'app è in background. Potrebbe essere più veloce dei messenger esterni.',
			'notificationSettings.activeOfferAlerts.label' => 'Avvisi offerta attiva',
			'notificationSettings.activeOfferAlerts.description' => ({required Object app}) => 'Se abilitato, ${app} ti avviserà quando lo stato della tua offerta attiva cambia. Il servizio in background resta attivo solo finché hai un\'offerta attiva.',
			'wallet.details.title' => 'Dettagli del portafoglio',
			'wallet.details.pendingTitle' => 'Transazioni in sospeso',
			'wallet.details.finishedTitle' => 'Transazioni completate',
			'wallet.title' => 'Portafoglio',
			'wallet.description' => 'Gestisci le impostazioni del tuo portafoglio Lightning',
			'wallet.missingReceiving.title' => 'Portafoglio di ricezione richiesto',
			'wallet.missingReceiving.message' => 'Nessun portafoglio configurato per ricevere. Aggiungine uno nelle impostazioni Portafoglio per accettare offerte.',
			'wallet.missingReceiving.openSettings' => 'Impostazioni portafoglio',
			'wallet.incompatibleReceiving.title' => 'Serve un portafoglio BOLT11',
			'wallet.incompatibleReceiving.message' => 'Questo coordinatore può pagare questa offerta solo tramite BOLT11.',
			'wallet.incompatibleReceiving.explanation' => 'Il tuo portafoglio di ricezione supporta le offerte BOLT12, ma non può creare la fattura BOLT11 richiesta. Aggiungi un portafoglio di ricezione compatibile con BOLT11.',
			'nwc.title' => 'Nostr Wallet Connect (NWC)',
			'nwc.description' => 'Connetti il tuo portafoglio Lightning tramite NWC',
			'nwc.labels.connectionString' => 'Stringa di Connessione NWC',
			'nwc.labels.hint' => 'nostr+walletconnect://...',
			'nwc.labels.status' => 'Stato Connessione',
			'nwc.labels.connected' => 'Connesso',
			'nwc.labels.disconnected' => 'Disconnesso',
			'nwc.labels.scanQrCode' => 'Scansiona il codice QR con la tua connessione NWC',
			'nwc.labels.balance' => 'Saldo',
			'nwc.labels.budget' => 'Budget',
			'nwc.labels.usedBudget' => 'Usato',
			'nwc.labels.totalBudget' => 'Totale',
			'nwc.labels.renewsIn' => 'Si rinnova tra',
			'nwc.labels.renewalPeriod' => 'Periodo di Rinnovo',
			'nwc.labels.relay' => 'Relay',
			'nwc.labels.relays' => 'Relay',
			'nwc.prompts.enter' => 'Inserisci la tua stringa di connessione NWC',
			'nwc.prompts.connect' => 'Connetti Portafoglio',
			'nwc.prompts.disconnect' => 'Disconnetti',
			'nwc.prompts.confirmDisconnect' => 'Sei sicuro di voler disconnettere il tuo portafoglio NWC?',
			'nwc.prompts.pasteConnection' => 'Incolla stringa di connessione',
			'nwc.prompts.chooseMethod' => 'Scegli come connettere il tuo portafoglio Lightning',
			'nwc.prompts.howToGet' => 'Non hai ancora una connessione NWC? Scopri come ottenerla!',
			'nwc.prompts.learnMore' => 'Scopri di più su NWC',
			'nwc.actions.connectAlbyGo' => 'Connetti con Alby Go',
			'nwc.actions.connectNwc' => 'Scansiona QR Code NWC',
			'nwc.feedback.connected' => 'Portafoglio NWC connesso con successo!',
			'nwc.feedback.disconnected' => 'Portafoglio NWC disconnesso',
			'nwc.feedback.connecting' => 'Connessione al portafoglio NWC...',
			'nwc.feedback.loadingWalletInfo' => 'Caricamento informazioni portafoglio...',
			'nwc.errors.connecting' => ({required Object details}) => 'Errore nella connessione a NWC: ${details}',
			'nwc.errors.disconnecting' => ({required Object details}) => 'Errore nella disconnessione da NWC: ${details}',
			'nwc.errors.invalid' => 'Stringa di connessione NWC non valida',
			'nwc.errors.required' => 'La stringa di connessione NWC è obbligatoria',
			'nwc.errors.loadingBalance' => 'Impossibile caricare il saldo del portafoglio',
			'nwc.errors.loadingBudget' => 'Impossibile caricare il budget del portafoglio',
			'nwc.time.minutes' => ({required Object count}) => '${count}m',
			'nwc.time.hours' => ({required Object count}) => '${count}h',
			'nwc.time.days' => ({required Object count}) => '${count}g',
			'nwc.time.justNow' => 'adesso',
			'nekoManagement.title' => 'Neko',
			'relays.title' => 'Relay',
			'relays.coordinatorRelays' => 'Relay del coordinatore',
			'relays.discoveryRelays' => 'Relay di scoperta',
			'relays.status.connected' => 'Connesso',
			'relays.status.connecting' => 'Connessione',
			'relays.status.reconnecting' => 'Riconnessione',
			'relays.status.disconnected' => 'Disconnesso',
			'relays.popup.title' => ({required Object connected, required Object total}) => 'Relay (${connected}/${total} connessi)',
			'relays.popup.connectingMessage' => 'Connessione ai relay...',
			'offerNotifications.activeService.title' => 'In attesa di nuove offerte',
			'offerNotifications.activeService.body' => ({required Object app}) => 'Servizio in background che monitora gli eventi Nostr delle offerte ${app}.',
			'offerNotifications.activeOfferService.title' => ({required Object amount}) => 'Monitoraggio offerta attiva · ${amount}',
			'offerNotifications.activeOfferService.body' => 'Servizio Nostr monitora aggiornamenti',
			'offerNotifications.funded.title' => 'Offerta finanziata',
			'offerNotifications.funded.body' => 'La tua fattura hold è stata accettata. L\'offerta è ora attiva.',
			'offerNotifications.reserved.title' => 'Offerta prenotata',
			'offerNotifications.reserved.body' => 'Un taker ha prenotato la tua offerta.',
			'offerNotifications.blikReady.title' => ({required Object code}) => 'Codice ${code} pronto',
			'offerNotifications.blikReady.body' => ({required Object code}) => 'Il tuo codice ${code} è pronto per essere visualizzato.',
			'offerNotifications.newOffer.title' => 'Nuova offerta disponibile',
			'offerNotifications.newOffer.body' => ({required Object amount, required Object currency, required Object sats}) => '${amount} ${currency} · ${sats}',
			'offerNotifications.newOffer.premiumSuffix' => ({required Object percent}) => '+${percent}% premio',
			'offerNotifications.newOffer.discountSuffix' => ({required Object percent}) => '-${percent}% sconto',
			'offerNotifications.categories.shop' => 'Negozio',
			'offerNotifications.categories.atm' => 'ATM',
			'offerNotifications.categories.online' => 'Online',
			'offerNotifications.blikPendingReminder.title' => ({required Object code}) => '${code} in attesa di azione',
			'offerNotifications.blikPendingReminder.body' => ({required Object code}) => 'Conferma il pagamento o segna il codice ${code} come non valido.',
			'offerNotifications.takerCharged.title' => ({required Object code}) => '${code} addebitato',
			'offerNotifications.takerCharged.body' => ({required Object code}) => 'Il taker segnala che il ${code} è stato addebitato. Conferma o segna come non valido.',
			'offerNotifications.invalidBlik.title' => ({required Object code}) => '${code} non valido',
			'offerNotifications.invalidBlik.body' => ({required Object code}) => 'Il maker ha contrassegnato il tuo codice ${code} come non valido.',
			'offerNotifications.takerPaid.title' => 'Pagamento ricevuto',
			'offerNotifications.takerPaid.body' => 'Il tuo pagamento Lightning è stato inviato.',
			'altstore.dialogTitle' => 'AltStore Non Installato',
			'altstore.step1Title' => 'Scarica e installa AltStore PAL',
			'altstore.step1Button' => 'altstore.io/download',
			'altstore.step1Warning' => 'Hai bisogno di Safari per installare AltStore PAL!',
			'altstore.step2Title' => ({required Object app}) => 'Installa ${app}',
			'altstore.step2Button' => ({required Object app}) => 'Installa ${app}',
			'altstore.step2Fallback' => 'Non funziona? Incolla la sorgente in AltStore',
			'altstore.approvalNotice' => ({required Object app, required Object paymentSystem}) => '${app} è in attesa dell\'approvazione iOS di Apple. Nel frattempo, installa BitBlik: stesso codice, supporta ${paymentSystem}. Cambia paese/sistema di pagamento nelle Impostazioni.',
			'takerBond.title' => 'Cauzione richiesta',
			'takerBond.why' => 'Blocca una piccola cauzione per riservare questa offerta. Con un buono storico presso questo coordinatore non servirà più.',
			'takerBond.returned' => 'Ti viene restituita dopo uno scambio riuscito.',
			'takerBond.lost' => 'La perdi se annulli, se scade il tempo o se perdi una controversia.',
			'takerBond.ready' => 'Appena arriva la cauzione, l\'offerta è riservata e il tempo inizia a scorrere. Tieni pronta la tua app bancaria.',
			'takerBond.payWith' => ({required Object wallet}) => 'Paga con ${wallet}',
			'takerBond.paying' => 'Pagamento in corso…',
			'takerBond.autoPay' => 'Paga le cauzioni automaticamente',
			'takerBond.waiting' => ({required Object time}) => 'In attesa della cauzione, restano ${time}',
			'takerBond.ended' => 'Questa offerta non è più disponibile: il tempo è scaduto o qualcuno è stato più veloce. Se hai pagato, la cauzione ti viene restituita.',
			'takerBond.takenTitle' => 'Qualcuno è stato più veloce',
			'takerBond.takenBody' => 'Un altro taker ha prenotato questa offerta prima di te.',
			'takerBond.timeUpTitle' => 'Tempo scaduto',
			'takerBond.timeUpBody' => 'La cauzione non è arrivata in tempo, quindi l\'offerta non è stata prenotata.',
			'takerBond.closedTitle' => 'Offerta chiusa',
			'takerBond.closedBody' => 'Questa offerta non è più disponibile.',
			'takerBond.ifPaid' => 'La tua richiesta di cauzione è stata annullata. Se hai già pagato, i sats tornano automaticamente nel tuo portafoglio.',
			'takerBond.fasterHint' => 'Vuoi essere più veloce la prossima volta? Lascia che l\'app paghi le cauzioni automaticamente da un portafoglio collegato.',
			'takerBond.fasterSetUp' => 'Configura il pagamento automatico',
			'takerBond.result.title' => 'Cauzione',
			'takerBond.result.held' => 'bloccata',
			'takerBond.result.heldInfo' => 'Ti viene restituita dopo uno scambio riuscito.',
			'takerBond.result.returning' => 'in restituzione',
			'takerBond.result.returningInfo' => 'Sta tornando da te.',
			'takerBond.result.returned' => 'restituita',
			'takerBond.result.returnedInfo' => 'È di nuovo tua. Alcuni portafogli impiegano un momento a mostrarla.',
			'takerBond.result.dispute' => 'in controversia',
			'takerBond.result.disputeInfo' => 'Il coordinatore la trattiene fino alla decisione sulla controversia.',
			'takerBond.result.inReview' => 'in verifica',
			'takerBond.result.inReviewInfo' => 'Il coordinatore sta decidendo se restituirtela.',
			'takerBond.result.kept' => 'trattenuta',
			'takerBond.result.keptInfo' => 'Il coordinatore l\'ha trattenuta perché hai annullato, è scaduto il tempo o hai perso una controversia.',
			'takerBond.result.keptReviewableInfo' => 'Il coordinatore l\'ha trattenuta perché hai annullato o è scaduto il tempo. Se non è stata colpa tua, puoi chiedere una verifica.',
			'takerBond.result.keptAfterReviewInfo' => 'Il coordinatore l\'ha trattenuta anche dopo una verifica.',
			'takerBond.result.askReview' => 'Chiedi una verifica',
			'takerBond.back' => 'Torna alle offerte',
			'takerBond.noWallet' => 'Nessun portafoglio in grado di pagare è collegato. Collegane uno o paga da un\'altra app.',
			'takerBond.paymentFailed' => ({required Object details}) => 'Il pagamento non è riuscito: ${details}',
			'takerBond.settingsTitle' => 'Cauzione del taker',
			'takerBond.settingsIntro' => 'I coordinatori possono chiedere ai taker una cauzione rimborsabile prima di riservare un\'offerta.',
			'takerBond.autoPayDescription' => ({required Object percent}) => 'Riservando un\'offerta la cauzione viene pagata subito, senza chiedere. Sopra il ${percent}% dell\'offerta viene sempre chiesta conferma.',
			'takerBond.payFrom' => 'Paga da',
			'takerBond.defaultWallet' => 'Portafoglio di spesa predefinito',
			'takerBond.loseTitle' => ({required Object amount}) => 'Perderai ${amount}',
			'takerBond.loseBody' => 'Se lasci questa offerta adesso, il coordinatore trattiene la tua cauzione.',
			'takerBond.loseReview' => 'Se il codice non ha funzionato non per colpa tua, puoi annullare e chiedere una verifica al coordinatore. Una persona deciderà se restituirti la cauzione.',
			'takerBond.stay' => 'Tieni l\'offerta',
			'takerBond.cancelAndReview' => 'Annulla e chiedi una verifica',
			'takerBond.cancelAndLose' => 'Annulla e perdi la cauzione',
			'takerBond.noticeKept' => ({required Object amount}) => 'La tua cauzione di ${amount} è stata trattenuta. Chiedi una verifica',
			'takerBond.noticeInReview' => ({required Object amount}) => 'La tua cauzione di ${amount} è in verifica',
			'takerBond.noticeReturning' => ({required Object amount}) => 'La tua cauzione di ${amount} ti viene restituita',
			'takerBond.reviewTitle' => 'Verifica della cauzione',
			'takerBond.reviewIntro' => 'Spiega cosa è successo. Il coordinatore lo legge e decide se restituirti la cauzione. Puoi chiederlo una sola volta. Dopo l\'invio potrai aggiungere screenshot.',
			'takerBond.reviewHint' => 'Cosa è successo?',
			'takerBond.reviewSend' => 'Invia',
			'takerBond.reviewWaiting' => ({required Object date}) => 'Il coordinatore decide entro il ${date}. Altrimenti la cauzione resta trattenuta. Aggiungi qui sotto uno screenshot del codice o dell\'errore e torna a controllare se ci sono domande.',
			'takerBond.reviewReturned' => 'Il coordinatore ti restituisce la cauzione. L\'app la incassa sul tuo portafoglio; fino ad allora tienila installata.',
			'takerBond.reviewOver' => 'Non c\'è altro da fare. Questa cauzione è definita.',
			'takerBond.makerNoteTitle' => 'Il codice non ha funzionato?',
			'takerBond.makerNoteHint' => 'Cosa è successo? (facoltativo)',
			'takerBond.makerNoteHelp' => 'Lo vede solo il coordinatore. Aiuta se il taker chiede indietro la cauzione.',
			'takerBond.makerNoteConfirm' => 'Sì, non è valido',
			'takerBond.autoPayHint' => 'Più veloce la prossima volta: la cauzione viene pagata appena prenoti. Torna in questo portafoglio dopo uno scambio riuscito.',
			'takerBond.tipTitle' => 'Più veloce la prossima volta',
			_ => null,
		} ?? switch (path) {
			'takerBond.tipConnect' => 'Collega un portafoglio che può pagare e l\'app pagherà la cauzione appena prenoti. Nessun codice da scansionare e meno rischio che qualcun altro sia più veloce.',
			'takerBond.tipSetUp' => 'Configura ora (chiude questa cauzione)',
			_ => null,
		};
	}
}
