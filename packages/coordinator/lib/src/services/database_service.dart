import 'dart:convert';

import 'package:postgres/postgres.dart';
import 'package:bolt11_decoder/bolt11_decoder.dart';
import 'package:dotenv/dotenv.dart';
import 'package:bitblik_core/core.dart';
import '../logging/app_logger.dart';
import '../models/outgoing_payment_attempt.dart';
import '../models/pending_offer_intent.dart';
import '../models/stored_setting.dart';
import '../models/taker_bond.dart';
import '../models/taker_trust.dart';
import '../models/offer_initiation_receipt.dart';

/// Context for a single offer state transition, recorded in
/// `offer_state_history` when [DatabaseService.recordStateHistory] is on.
///
/// [trigger] is the cause class: `user_action` (an RPC from maker/taker),
/// `timeout` (a server timer fired), `auto` (a coordinator-driven follow-up such
/// as the settlement/payout tail) or `coordinator`. When a status-changing DB
/// call supplies no meta, the transition is still recorded with trigger `auto`.
class StateTransitionMeta {
  final String trigger;
  final String? event;
  final String? actor;
  final String? actorPubkey;
  final Map<String, dynamic>? extra;

  const StateTransitionMeta({
    required this.trigger,
    this.event,
    this.actor,
    this.actorPubkey,
    this.extra,
  });

  static const StateTransitionMeta auto = StateTransitionMeta(trigger: 'auto');
}

/// A Telegram message sent for an offer, tracked so it can be edited later.
class TelegramOfferMessage {
  final String offerId;
  final String chatId;
  final int messageId;
  final String messageText;

  const TelegramOfferMessage({
    required this.offerId,
    required this.chatId,
    required this.messageId,
    required this.messageText,
  });
}

class DatabaseService {
  static final RegExp _uuidLikePattern = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  PostgreSQLConnection? _connection;
  late DotEnv _env;
  bool _auditTableReady = false;
  bool _stateHistoryTableReady = false;

  /// When true, every offer status change is appended to `offer_state_history`.
  /// Enabled for the generic YAML flow, where it replaces the log_audit trail.
  bool recordStateHistory = false;

  /// States in which a taker has not done their part yet. A taker can have one
  /// offer at a time in these; see [updateOfferRawStatusIfCurrent].
  List<String> openReservationStates = const [];

  DatabaseService({PostgreSQLConnection? connection}) : _connection = connection {
    _env = DotEnv(includePlatformEnvironment: true)..load();
  }

  Future<void> connect() async {
    if (_connection?.isClosed == false) {
      return; // Already connected
    }

    final dbHost = _env['DB_HOST'] ?? 'localhost';
    final dbPort = int.tryParse(_env['DB_PORT'] ?? '') ?? 5432;
    final dbName = _env['DB'] ?? 'bitblik';
    final dbUser = _env['DB_USER'] ?? 'postgres';
    final dbPassword = _env['DB_PASSWORD'] ?? '**********';

    _connection = PostgreSQLConnection(
      dbHost,
      dbPort,
      dbName,
      username: dbUser,
      password: dbPassword,
    );
    try {
      await _connection!.open();
      AppLogger.info('Database connection established.',
          action: 'database.connection.opened');
      await _ensureOffersTable();
      await _ensureLogAuditTable();
      await _ensureOfferStateHistoryTable();
      await _ensureOutgoingPaymentAttemptsTable();
      await ensurePendingOfferIntentsTable();
      await ensureOfferInitiationReceiptsTable();
      await ensureTakerBondsTable();
      await _ensureSettingsTable();
      await _backfillDisputeAt();
      await _ensureTelegramOfferMessagesTable();
    } catch (e) {
      AppLogger.severe(
        'Error connecting to database: $e',
        action: 'database.connection.error',
        error: e,
      );
      _connection = null;
      rethrow;
    }
  }

  Future<void> disconnect() async {
    await _connection?.close();
    _connection = null;
    AppLogger.info('Database connection closed.',
        action: 'database.connection.closed');
  }

  /// Additive migration: old readers ignore this table. Do not drop it on
  /// rollback; it may be the only recovery material for a wallet-held invoice.
  Future<void> ensurePendingOfferIntentsTable() async {
    if (_connection == null) throw StateError('Database not connected.');
    await _connection!.execute('''
      CREATE TABLE IF NOT EXISTS pending_offer_intents (
        payment_hash TEXT PRIMARY KEY,
        payment_system TEXT NOT NULL,
        data JSONB NOT NULL,
        expires_at TIMESTAMPTZ NOT NULL,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      )
    ''');
    await _connection!.execute('''CREATE INDEX IF NOT EXISTS idx_pending_offer_market_hash
      ON pending_offer_intents (payment_system, payment_hash)''');
  }

  Future<void> ensureOfferInitiationReceiptsTable() async {
    if (_connection == null) throw StateError('Database not connected.');
    await _connection!.execute('''CREATE TABLE IF NOT EXISTS offer_initiation_receipts (
      payment_system TEXT NOT NULL,
      maker_pubkey TEXT NOT NULL,
      operation_id TEXT NOT NULL,
      fingerprint TEXT NOT NULL,
      payment_hash TEXT NOT NULL UNIQUE,
      quote JSONB NOT NULL,
      hold_invoice TEXT,
      created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
      PRIMARY KEY (payment_system, maker_pubkey, operation_id)
    )''');
  }

  /// The claim and secret recovery intent commit in one statement. Only the
  /// winner may call the wallet. A lost commit acknowledgement never permits
  /// retrying creation; a later lookup reads the retained claim instead.
  Future<bool> claimOfferInitiation({
    required String operationId,
    required String fingerprint,
    required PendingOfferIntent intent,
    required Map<String, dynamic> quote,
  }) async {
    if (_connection == null) throw StateError('Database not connected.');
    final rows = await _connection!.query('''WITH claimed AS (
      INSERT INTO offer_initiation_receipts
        (payment_system, maker_pubkey, operation_id, fingerprint, payment_hash, quote)
      VALUES (@market, @maker, @operation, @fingerprint, @hash, @quote::jsonb)
      ON CONFLICT (payment_system, maker_pubkey, operation_id) DO NOTHING
      RETURNING payment_hash
    ) INSERT INTO pending_offer_intents
        (payment_hash, payment_system, data, expires_at)
      SELECT payment_hash, @market, @data::jsonb, @expires FROM claimed
      RETURNING payment_hash''', substitutionValues: {
      'market': intent.paymentSystem,
      'maker': intent.data['makerId'],
      'operation': operationId,
      'fingerprint': fingerprint,
      'hash': intent.paymentHash,
      'quote': jsonEncode(quote),
      'data': jsonEncode(intent.data),
      'expires': intent.expiresAt.toUtc(),
    });
    return rows.isNotEmpty;
  }

  Future<OfferInitiationReceipt?> getOfferInitiation({
    required String paymentSystem,
    required String makerId,
    required String operationId,
  }) async {
    if (_connection == null) throw StateError('Database not connected.');
    final rows = await _connection!.query('''SELECT fingerprint, payment_hash, quote, hold_invoice
      FROM offer_initiation_receipts WHERE payment_system = @market
      AND maker_pubkey = @maker AND operation_id = @operation''', substitutionValues: {
      'market': paymentSystem, 'maker': makerId, 'operation': operationId,
    });
    if (rows.isEmpty) return null;
    final row = rows.single;
    return OfferInitiationReceipt(fingerprint: row[0] as String,
        paymentHash: row[1] as String,
        quote: Map<String, dynamic>.from(row[2] as Map),
        holdInvoice: row[3] as String?);
  }

  /// First known invoice wins; retries cannot replace the original result.
  /// No matching row is normal for intents created before receipt support.
  Future<void> saveOfferInitiationInvoice(String paymentHash, String invoice) async {
    if (_connection == null) throw StateError('Database not connected.');
    if (invoice.isEmpty) throw ArgumentError('Invoice must not be empty');
    await _connection!.execute('''UPDATE offer_initiation_receipts
      SET hold_invoice = COALESCE(hold_invoice, @invoice)
      WHERE payment_hash = @hash''', substitutionValues: {
      'hash': paymentHash, 'invoice': invoice,
    });
  }

  /// Additive migration. Do not drop on rollback: the preimages are the only
  /// way to settle bonds that wallets still hold.
  Future<void> ensureTakerBondsTable() async {
    if (_connection == null) throw StateError('Database not connected.');
    await _connection!.execute('''CREATE TABLE IF NOT EXISTS taker_bonds (
      payment_hash TEXT PRIMARY KEY,
      offer_id UUID NOT NULL REFERENCES offers(id),
      taker_pubkey TEXT NOT NULL,
      payment_system TEXT NOT NULL,
      backend_type TEXT NOT NULL,
      amount_sats BIGINT NOT NULL,
      preimage TEXT NOT NULL,
      invoice TEXT,
      state TEXT NOT NULL,
      reserve_params JSONB NOT NULL,
      client_version TEXT,
      refund_invoice TEXT,
      refund_offer TEXT,
      reason TEXT,
      expires_at TIMESTAMPTZ NOT NULL,
      held_at TIMESTAMPTZ,
      decided_at TIMESTAMPTZ,
      review_note TEXT,
      review_requested_at TIMESTAMPTZ,
      review_decided_at TIMESTAMPTZ,
      created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
      updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
    )''');
    await _connection!.execute(
        """CREATE UNIQUE INDEX IF NOT EXISTS idx_taker_bonds_one_pending
      ON taker_bonds (offer_id, taker_pubkey) WHERE state = 'pending'""");
    await _connection!
        .execute('''CREATE INDEX IF NOT EXISTS idx_taker_bonds_state
      ON taker_bonds (payment_system, state)''');
    await _connection!
        .execute('''CREATE INDEX IF NOT EXISTS idx_taker_bonds_expires
      ON taker_bonds (payment_system, expires_at)''');
    await _connection!
        .execute('''CREATE INDEX IF NOT EXISTS idx_taker_bonds_taker
      ON taker_bonds (taker_pubkey)''');
    // Reservations a taker gave up or let run out, with or without a bond. The
    // offer itself forgets its taker.
    await _connection!.execute('''CREATE TABLE IF NOT EXISTS taker_abandonments (
      id BIGSERIAL PRIMARY KEY,
      offer_id UUID NOT NULL REFERENCES offers(id),
      taker_pubkey TEXT NOT NULL,
      bond_hash TEXT REFERENCES taker_bonds(payment_hash),
      created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
    )''');
    await _connection!
        .execute('''CREATE INDEX IF NOT EXISTS idx_taker_abandonments_taker
      ON taker_abandonments (taker_pubkey, created_at)''');
  }

  Future<void> _ensureSettingsTable() async {
    await _connection!.execute('''CREATE TABLE IF NOT EXISTS coordinator_settings (
      payment_system TEXT NOT NULL,
      key TEXT NOT NULL,
      value TEXT,
      revision INTEGER NOT NULL,
      updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
      PRIMARY KEY (payment_system, key)
    )''');
  }

  /// Null when the operator never changed this setting.
  Future<StoredSetting?> getSetting(String paymentSystem, String key) async {
    if (_connection == null) throw StateError('Database not connected.');
    final rows = await _connection!.query('''
      SELECT value, revision FROM coordinator_settings
      WHERE payment_system = @market AND key = @key''', substitutionValues: {
      'market': paymentSystem,
      'key': key,
    });
    return rows.isEmpty
        ? null
        : StoredSetting(rows.single[0] as String?, rows.single[1] as int);
  }

  /// Null, without a change, unless [expectedRevision] is still current. It is
  /// 0 for a setting that was never changed.
  Future<StoredSetting?> saveSetting(
      String paymentSystem, String key, String? value,
      {required int expectedRevision}) async {
    if (_connection == null) throw StateError('Database not connected.');
    final values = {
      'market': paymentSystem,
      'key': key,
      'value': value,
      'expected': expectedRevision,
    };
    final rows = await _connection!.query(
        expectedRevision == 0
            ? '''INSERT INTO coordinator_settings
                 (payment_system, key, value, revision)
               VALUES (@market, @key, @value, @expected + 1)
               ON CONFLICT DO NOTHING
               RETURNING value, revision'''
            : '''UPDATE coordinator_settings
               SET value = @value, revision = revision + 1, updated_at = NOW()
               WHERE payment_system = @market AND key = @key
                 AND revision = @expected
               RETURNING value, revision''',
        substitutionValues: values);
    return rows.isEmpty
        ? null
        : StoredSetting(rows.single[0] as String?, rows.single[1] as int);
  }

  /// False when [takerPubkey] has the track record that [trust] asks for, and
  /// had no dispute in that time.
  /// Disputes that the taker won, so that they were or are being paid, and those
  /// ruled no-fault do not count.
  ///
  /// Abandoning a reservation starts the record over: only trades completed
  /// after it count, unless the operator returned the bond in a review.
  Future<bool> takerNeedsBond(String takerPubkey, TakerTrust trust) async {
    if (_connection == null) throw StateError('Database not connected.');
    final rows = await _connection!.query("""
      SELECT COUNT(*) FILTER (WHERE completed) >= CAST(@trades AS INT)
         AND COUNT(DISTINCT maker_pubkey) FILTER (WHERE completed)
           >= CAST(@makers AS INT)
         AND COUNT(*) FILTER (WHERE disputed) = 0
      FROM (
        SELECT maker_pubkey,
          status = 'takerPaid'
            AND taker_paid_at > GREATEST(since, (
              SELECT MAX(a.created_at) FROM taker_abandonments AS a
              LEFT JOIN taker_bonds AS b ON b.payment_hash = a.bond_hash
              WHERE a.taker_pubkey = @taker
                AND (b.review_decided_at IS NULL
                  OR b.state NOT IN ('refundDue', 'refunding', 'refunded'))
            )) AS completed,
          dispute_at > since
            AND status NOT IN ('payingTaker', 'takerPaymentFailed', 'takerPaid')
            AND NOT EXISTS (
              SELECT 1 FROM offer_state_history AS h
              WHERE h.offer_id = o.id AND h.event = 'resolve_dispute_no_fault')
            AS disputed
        FROM offers AS o,
          (SELECT NOW() - make_interval(days => CAST(@days AS INT)) AS since)
            AS span
        WHERE taker_pubkey = @taker
      ) AS recent""", substitutionValues: {
      'taker': takerPubkey,
      'trades': trust.trades,
      'makers': trust.makers,
      'days': trust.days,
    });
    return rows.single[0] != true;
  }

  /// Whether [takerPubkey] still has to do their part on some offer.
  Future<bool> takerHasOpenReservation(String takerPubkey) async {
    if (_connection == null) throw StateError('Database not connected.');
    final rows = await _connection!.query('''SELECT 1 FROM offers
      WHERE taker_pubkey = @taker
        AND status = ANY(CAST(@states AS TEXT[])) LIMIT 1''',
        substitutionValues: {
          'taker': takerPubkey,
          'states': openReservationStates,
        });
    return rows.isNotEmpty;
  }

  /// False, without storing it, when there are already [maxUnpaid] bonds that
  /// were never paid and expire after [unpaidSince].
  Future<bool> createTakerBond(TakerBond bond,
      {required int maxUnpaid, required DateTime unpaidSince}) async {
    if (_connection == null) throw StateError('Database not connected.');
    final result = await _connection!.query('''INSERT INTO taker_bonds
        (payment_hash, offer_id, taker_pubkey, payment_system, backend_type,
         amount_sats, preimage, invoice, state, reserve_params, client_version,
         expires_at)
      SELECT @hash, @offer, @taker, @market, @backend, @amount, @preimage,
        @invoice, @state, @params::jsonb, @client, @expires
      WHERE (SELECT COUNT(*) FROM taker_bonds
        WHERE payment_system = @market AND held_at IS NULL
          AND expires_at > @unpaid_since
          AND expires_at < @unpaid_until) < @max_unpaid''', substitutionValues: {
      'unpaid_since': unpaidSince.toUtc(),
      // Ignores rows from a time when the clock was wrong.
      'unpaid_until': bond.expiresAt.toUtc().add(const Duration(minutes: 1)),
      'max_unpaid': maxUnpaid,
      'hash': bond.paymentHash,
      'offer': bond.offerId,
      'taker': bond.takerPubkey,
      'market': bond.paymentSystem,
      'backend': bond.backendType,
      'amount': bond.amountSats,
      'preimage': bond.preimage,
      'invoice': bond.invoice,
      'state': bond.state.name,
      'params': jsonEncode(bond.reserveParams),
      'client': bond.clientVersion,
      'expires': bond.expiresAt.toUtc(),
    });
    return result.affectedRowCount == 1;
  }

  /// Paid bonds of [taker] whose outcome is open or can still change: those
  /// owed back first, then the newest. Of the kept ones, only those decided
  /// after [keptAfter].
  Future<List<TakerBond>> getUnsettledTakerBonds(
      String paymentSystem, String taker,
      {required DateTime keptAfter, required int limit}) async {
    final bonds = await _queryTakerBonds('''payment_system = @market
        AND taker_pubkey = @taker AND held_at IS NOT NULL
        AND (state IN ('held', 'securing', 'secured', 'forfeiting', 'inReview',
            'refundDue', 'refunding')
          OR state = 'forfeited' AND review_requested_at IS NULL
            AND decided_at > @kept_after)''', {
      'market': paymentSystem,
      'taker': taker,
      'kept_after': keptAfter.toUtc(),
    });
    const owed = {TakerBondState.refundDue, TakerBondState.refunding};
    return [
      ...bonds.where((b) => owed.contains(b.state)),
      ...bonds.where((b) => !owed.contains(b.state)),
    ].take(limit).toList();
  }

  Future<void> saveTakerBondInvoice(String paymentHash, String invoice) async {
    if (_connection == null) throw StateError('Database not connected.');
    await _connection!.execute(
        'UPDATE taker_bonds SET invoice = @invoice WHERE payment_hash = @hash',
        substitutionValues: {'hash': paymentHash, 'invoice': invoice});
  }

  /// Compare-and-set on the bond state. Returns false when the bond is no
  /// longer in [from], i.e. somebody else already decided.
  Future<bool> moveTakerBond(
    String paymentHash, {
    required TakerBondState from,
    required TakerBondState to,
    String? reason,
    String? refundInvoice,
    String? refundOffer,
  }) async {
    if (_connection == null) throw StateError('Database not connected.');
    final setsRefund = refundInvoice != null || refundOffer != null;
    final result = await _connection!.query('''UPDATE taker_bonds SET
        state = @to, updated_at = NOW()
        ${reason == null ? '' : ', reason = @reason'}
        ${setsRefund ? ', refund_invoice = @refund_invoice, refund_offer = @refund_offer' : ''}
      WHERE payment_hash = @hash AND state = @from''', substitutionValues: {
      'hash': paymentHash,
      'from': from.name,
      'to': to.name,
      if (reason != null) 'reason': reason,
      if (setsRefund) 'refund_invoice': refundInvoice,
      if (setsRefund) 'refund_offer': refundOffer,
    });
    return result.affectedRowCount == 1;
  }

  Future<TakerBond?> getTakerBond(String paymentHash) async =>
      (await _queryTakerBonds('payment_hash = @hash', {'hash': paymentHash}))
          .firstOrNull;

  /// Newest first; every taker's when [takerPubkey] is null.
  Future<List<TakerBond>> getTakerBondsForOffer(String offerId,
          {String? takerPubkey}) =>
      _queryTakerBonds(
          'offer_id = @offer'
          '${takerPubkey == null ? '' : ' AND taker_pubkey = @taker'}',
          {
            'offer': offerId,
            if (takerPubkey != null) 'taker': takerPubkey,
          });

  Future<List<TakerBond>> getPendingTakerBonds(
          String paymentSystem, String takerPubkey) =>
      _queryTakerBonds(
          "payment_system = @market AND taker_pubkey = @taker "
          "AND state = 'pending'",
          {'market': paymentSystem, 'taker': takerPubkey});

  /// Bonds with a wallet call to make or to watch.
  Future<List<TakerBond>> getOpenTakerBonds(String paymentSystem) =>
      _queryTakerBonds(
          'payment_system = @market AND state = ANY(CAST(@states AS TEXT[]))', {
        'market': paymentSystem,
        'states': [for (final s in TakerBondState.open) s.name],
      });

  Future<List<TakerBond>> _queryTakerBonds(
      String where, Map<String, dynamic> values) async {
    if (_connection == null) throw StateError('Database not connected.');
    final rows = await _connection!.query(
        'SELECT * FROM taker_bonds WHERE $where ORDER BY created_at DESC',
        substitutionValues: values);
    return [
      for (final row in rows.map((r) => r.toColumnMap()))
        TakerBond(
          paymentHash: row['payment_hash'] as String,
          offerId: row['offer_id'].toString(),
          takerPubkey: row['taker_pubkey'] as String,
          paymentSystem: row['payment_system'] as String,
          backendType: row['backend_type'] as String,
          amountSats: row['amount_sats'] as int,
          preimage: row['preimage'] as String,
          updatedAt: (row['updated_at'] as DateTime).toUtc(),
          invoice: row['invoice'] as String?,
          state: TakerBondState.values.byName(row['state'] as String),
          reserveParams: Map<String, dynamic>.from(row['reserve_params'] as Map),
          clientVersion: row['client_version'] as String?,
          refundInvoice: row['refund_invoice'] as String?,
          refundOffer: row['refund_offer'] as String?,
          reason: row['reason'] as String?,
          expiresAt: (row['expires_at'] as DateTime).toUtc(),
          heldAt: (row['held_at'] as DateTime?)?.toUtc(),
          decidedAt: (row['decided_at'] as DateTime?)?.toUtc(),
          reviewNote: row['review_note'] as String?,
          reviewRequestedAt: (row['review_requested_at'] as DateTime?)?.toUtc(),
          reviewDecidedAt: (row['review_decided_at'] as DateTime?)?.toUtc(),
        ),
    ];
  }

  /// Reopens a kept bond for the operator. False when it is not kept, or was
  /// reviewed before.
  Future<bool> openTakerBondReview(String paymentHash, String note) async {
    if (_connection == null) throw StateError('Database not connected.');
    final result = await _connection!.query('''UPDATE taker_bonds SET
        state = 'inReview', review_note = @note, review_requested_at = NOW(),
        updated_at = NOW()
      WHERE payment_hash = @hash AND state = 'forfeited'
        AND review_requested_at IS NULL''', substitutionValues: {
      'hash': paymentHash,
      'note': note,
    });
    return result.affectedRowCount == 1;
  }

  /// The operator's ruling. False when the review is not open any more.
  Future<bool> closeTakerBondReview(String paymentHash,
      {required bool returnBond}) async {
    if (_connection == null) throw StateError('Database not connected.');
    final result = await _connection!.query('''UPDATE taker_bonds SET
        state = @to, reason = @reason, review_decided_at = NOW(),
        updated_at = NOW()
      WHERE payment_hash = @hash AND state = 'inReview' ''', substitutionValues: {
      'hash': paymentHash,
      'to': returnBond ? 'refundDue' : 'forfeited',
      'reason': returnBond ? 'returned after review' : 'kept after review',
    });
    return result.affectedRowCount == 1;
  }

  /// Ends reviews that were requested before [cutoff] without a ruling.
  Future<int> expireTakerBondReviews(
      String paymentSystem, DateTime cutoff) async {
    if (_connection == null) throw StateError('Database not connected.');
    final result = await _connection!.query('''UPDATE taker_bonds SET
        state = 'forfeited', reason = 'review ended without a ruling',
        review_decided_at = NOW(), updated_at = NOW()
      WHERE payment_system = @market AND state = 'inReview'
        AND review_requested_at < @cutoff''', substitutionValues: {
      'market': paymentSystem,
      'cutoff': cutoff.toUtc(),
    });
    return result.affectedRowCount;
  }

  /// Open reviews, oldest first.
  Future<List<TakerBond>> getTakerBondReviews(String paymentSystem) async {
    final bonds = await _queryTakerBonds(
        "payment_system = @market AND state = 'inReview'",
        {'market': paymentSystem});
    return bonds
      ..sort((a, b) => a.reviewRequestedAt!.compareTo(b.reviewRequestedAt!));
  }

  /// What this coordinator knows about a taker, for judging a review.
  Future<Map<String, int>> getTakerBondRecord(String takerPubkey) async {
    if (_connection == null) throw StateError('Database not connected.');
    final row = (await _connection!.query('''SELECT
        (SELECT COUNT(*) FROM offers
          WHERE taker_pubkey = @taker AND status = 'takerPaid'),
        COUNT(*) FILTER (WHERE held_at IS NOT NULL),
        COUNT(*) FILTER (WHERE state IN ('forfeiting', 'forfeited')),
        COUNT(*) FILTER (WHERE review_requested_at IS NOT NULL),
        COUNT(*) FILTER (WHERE review_decided_at IS NOT NULL
          AND state IN ('refundDue', 'refunding', 'refunded'))
      FROM taker_bonds WHERE taker_pubkey = @taker''',
            substitutionValues: {'taker': takerPubkey}))
        .single;
    return {
      'completed_trades': row[0] as int,
      'deposits': row[1] as int,
      'deposits_kept': row[2] as int,
      'reviews': row[3] as int,
      'reviews_returned': row[4] as int,
    };
  }

  /// Purpose of the outgoing payment that refunds a bond, followed by its hash.
  /// Such a payment depends on the bond, not on what happens to the offer.
  static const String bondRefundPurpose = 'taker_bond_refund:';

  /// SQL for the CTE that applies [decision] to the bond of the taker the offer
  /// had before the update. Runs in the same statement as the offer update.
  static String _bondDecisionCte(TakerBondDecision decision) {
    final (to, from) = switch (decision) {
      TakerBondDecision.secure => ("'securing'", "'held'"),
      TakerBondDecision.release => (
          "CASE WHEN b.state = 'secured' THEN 'refundDue' ELSE 'releasing' END",
          "'held', 'securing', 'secured'"
        ),
      TakerBondDecision.forfeit => (
          "CASE WHEN b.state = 'secured' THEN 'forfeited' ELSE 'forfeiting' END",
          "'held', 'securing', 'secured'"
        ),
    };
    return ''', bond AS (
            UPDATE taker_bonds AS b
            SET state = $to, reason = @bond_reason, decided_at = NOW(),
              updated_at = NOW()
            FROM updated
            WHERE b.offer_id = @id AND b.taker_pubkey = updated.old_taker
              AND b.state IN ($from)
          )''';
  }

  Future<void> savePendingOfferIntent(PendingOfferIntent intent) async {
    if (_connection == null) throw StateError('Database not connected.');
    // Deliberately no upsert: a collision must never overwrite recovery data.
    await _connection!.execute('''INSERT INTO pending_offer_intents
      (payment_hash, payment_system, data, expires_at)
      VALUES (@hash, @market, @data::jsonb, @expires)''', substitutionValues: {
      'hash': intent.paymentHash, 'market': intent.paymentSystem,
      'data': jsonEncode(intent.data), 'expires': intent.expiresAt.toUtc(),
    });
  }

  Future<List<PendingOfferIntent>> getPendingOfferIntents(String paymentSystem,
      {String? afterHash, int limit = 100}) async {
    if (_connection == null) throw StateError('Database not connected.');
    final rows = await _connection!.query('''SELECT payment_hash, data, expires_at
      FROM pending_offer_intents WHERE payment_system = @market
      ${afterHash == null ? '' : 'AND payment_hash > @after_hash'}
      ORDER BY payment_hash LIMIT @limit''', substitutionValues: {
      'market': paymentSystem, if (afterHash != null) 'after_hash': afterHash,
      'limit': limit.clamp(1, 100),
    });
    return rows.map((row) => PendingOfferIntent(paymentHash: row[0] as String,
        paymentSystem: paymentSystem, data: Map<String, dynamic>.from(row[1] as Map),
        expiresAt: (row[2] as DateTime).toUtc())).toList();
  }

  Future<void> deletePendingOfferIntent(String paymentHash) async {
    if (_connection == null) throw StateError('Database not connected.');
    await _connection!.execute('DELETE FROM pending_offer_intents WHERE payment_hash = @hash',
        substitutionValues: {'hash': paymentHash});
  }

  Future<void> _ensureOffersTable() async {
    if (_connection == null) throw StateError('Database not connected.');
    await _connection!.execute('''
      CREATE TABLE IF NOT EXISTS offers (
        id UUID PRIMARY KEY,
        amount_sats BIGINT NOT NULL,
        maker_fees BIGINT NOT NULL, -- Renamed
        maker_pubkey TEXT NOT NULL,
        taker_pubkey TEXT,
        taker_invoice TEXT,
        maker_refund_invoice TEXT,
        maker_refund_payment_hash TEXT,
        taker_invoice_fees BIGINT,
        blik_code TEXT,
        hold_invoice_payment_hash TEXT UNIQUE NOT NULL,
        hold_invoice_preimage TEXT NOT NULL,
        status TEXT NOT NULL,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        updated_at TIMESTAMPTZ,
        reserved_at TIMESTAMPTZ,
        blik_received_at TIMESTAMPTZ,
        maker_confirmed_at TIMESTAMPTZ,
        settled_at TIMESTAMPTZ,
        dispute_at TIMESTAMPTZ,
        taker_charged_at TIMESTAMPTZ,
        dispute_escalation_reason TEXT,
        taker_paid_at TIMESTAMPTZ,
        taker_fees BIGINT NULL, -- Renamed
        taker_payment_failure_reason TEXT NULL,
        fiat_amount NUMERIC,
        fiat_currency TEXT,
        category TEXT,
        premium_percent NUMERIC NOT NULL DEFAULT 0,
        bank TEXT
      );
    ''');
    await _connection!.execute('''
      ALTER TABLE offers
      ADD COLUMN IF NOT EXISTS state_revision BIGINT NOT NULL DEFAULT 0;
    ''');
    // LNURL payout was removed: drop the taker's Lightning-address column on
    // existing databases (fresh schemas above no longer create it).
    await _connection!.execute('''
      ALTER TABLE offers
      DROP COLUMN IF EXISTS taker_lightning_address;
    ''');
    await _connection!.execute('''
      ALTER TABLE offers
      ADD COLUMN IF NOT EXISTS category TEXT;
    ''');
    await _connection!.execute('''
      ALTER TABLE offers
      ADD COLUMN IF NOT EXISTS premium_percent NUMERIC NOT NULL DEFAULT 0;
    ''');
    await _connection!.execute('''
      ALTER TABLE offers
      ADD COLUMN IF NOT EXISTS taker_payment_failure_reason TEXT NULL;
    ''');
    await _connection!.execute('''
      ALTER TABLE offers
      ADD COLUMN IF NOT EXISTS maker_refund_invoice TEXT;
    ''');
    await _connection!.execute('''
      ALTER TABLE offers
      ADD COLUMN IF NOT EXISTS maker_refund_payment_hash TEXT;
    ''');
    await _connection!.execute('''
      CREATE UNIQUE INDEX IF NOT EXISTS idx_offers_maker_refund_payment_hash
        ON offers (maker_refund_payment_hash)
        WHERE maker_refund_payment_hash IS NOT NULL;
    ''');
    await _connection!.execute('''
      ALTER TABLE offers
      ADD COLUMN IF NOT EXISTS dispute_at TIMESTAMPTZ;
    ''');
    await _connection!.execute('''
      ALTER TABLE offers
      ADD COLUMN IF NOT EXISTS taker_charged_at TIMESTAMPTZ;
    ''');
    await _connection!.execute('''
      ALTER TABLE offers
      ADD COLUMN IF NOT EXISTS dispute_escalation_reason TEXT;
    ''');
    // Client (app/cli + version) that created the offer. Server-only column,
    // surfaced on the dashboard; never returned to clients.
    await _connection!.execute('''
      ALTER TABLE offers
      ADD COLUMN IF NOT EXISTS client_version TEXT;
    ''');
    // Bank the offer runs on, for bank-scoped markets (SK ATM: tatrabanka /
    // slsp / vub). Chosen by the maker at creation; null for bank-agnostic
    // markets. Drives the per-offer code-validity timeout.
    await _connection!.execute('''
      ALTER TABLE offers
      ADD COLUMN IF NOT EXISTS bank TEXT;
    ''');
    // Multi-bank SK offers: `banks` is every bank the maker accepts
    // (comma-joined, maker's order; NULL for a single-bank offer, whose bank
    // is `bank` alone), and `taker_bank` is the one the taker picked when
    // reserving. `bank` keeps the maker's first choice; the offer runs on
    // COALESCE(taker_bank, bank). taker_bank is cleared with the other taker
    // fields when a reservation is released.
    await _connection!.execute('''
      ALTER TABLE offers
      ADD COLUMN IF NOT EXISTS banks TEXT;
    ''');
    await _connection!.execute('''
      ALTER TABLE offers
      ADD COLUMN IF NOT EXISTS taker_bank TEXT;
    ''');
    // Composite (status, created_at DESC) serves both the status-equality
    // lookups (getOffersByStatus) AND their `ORDER BY created_at DESC LIMIT`
    // without a sort step. Leading column also answers plain `status =`/`ANY`
    // lookups, so the old single-column status index is redundant.
    await _connection!.execute('''
      CREATE INDEX IF NOT EXISTS idx_offers_status_created_at
        ON offers (status, created_at DESC);
    ''');
    await _connection!.execute('''
      DROP INDEX IF EXISTS idx_offers_status;
    ''');
    await _connection!.execute('''
      CREATE INDEX IF NOT EXISTS idx_offers_maker_pubkey ON offers (maker_pubkey);
    ''');
    await _connection!.execute('''
      CREATE INDEX IF NOT EXISTS idx_offers_taker_pubkey ON offers (taker_pubkey);
    ''');
    // getOffersFromLastHours: `WHERE created_at >= ? ORDER BY created_at DESC`.
    await _connection!.execute('''
      CREATE INDEX IF NOT EXISTS idx_offers_created_at
        ON offers (created_at DESC);
    ''');
    // Dashboard recent-offers list/pagination orders by the last activity
    // time. Expression index must match the query expression exactly.
    await _connection!.execute('''
      CREATE INDEX IF NOT EXISTS idx_offers_recent_sort
        ON offers (COALESCE(updated_at, created_at) DESC);
    ''');
    AppLogger.info('Offers table checked/created.',
        action: 'database.schema.offers.ready');
  }

  Future<void> _ensureOutgoingPaymentAttemptsTable() async {
    if (_connection == null) throw StateError('Database not connected.');
    await _connection!.execute('''
      CREATE TABLE IF NOT EXISTS outgoing_payment_attempts (
        id UUID PRIMARY KEY,
        offer_id UUID NOT NULL REFERENCES offers(id) ON DELETE CASCADE,
        purpose TEXT NOT NULL,
        generation INTEGER NOT NULL,
        payment_type TEXT NOT NULL,
        bolt11_invoice TEXT,
        bolt12_offer TEXT,
        expected_amount_sats BIGINT NOT NULL,
        fee_limit_sats BIGINT,
        backend_type TEXT NOT NULL,
        backend_payment_id TEXT,
        state TEXT NOT NULL,
        payment_hash TEXT,
        preimage TEXT,
        payer_proof TEXT,
        fee_paid_sats BIGINT,
        failure_reason TEXT,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        settled_at TIMESTAMPTZ,
        UNIQUE (offer_id, purpose, generation),
        CHECK (
          (payment_type = 'bolt11' AND bolt11_invoice IS NOT NULL AND bolt12_offer IS NULL)
          OR
          (payment_type = 'bolt12' AND bolt12_offer IS NOT NULL AND bolt11_invoice IS NULL)
        ),
        CHECK (state IN ('prepared','submitted','pending','succeeded','failed','unknown'))
      );
    ''');
    await _connection!.execute('''
      ALTER TABLE outgoing_payment_attempts
      ADD COLUMN IF NOT EXISTS revision BIGINT NOT NULL DEFAULT 0,
      ADD COLUMN IF NOT EXISTS offer_state_revision BIGINT NOT NULL DEFAULT 0;
    ''');
    await _connection!.execute('''
      CREATE INDEX IF NOT EXISTS idx_outgoing_attempts_nonterminal
        ON outgoing_payment_attempts (state, updated_at)
        WHERE state IN ('prepared','submitted','pending','unknown');
    ''');
  }

  Future<OutgoingPaymentAttempt> getOrCreateOutgoingPaymentAttempt({
    required String id,
    required String offerId,
    required String purpose,
    required int offerStateRevision,
    required OutgoingPaymentType paymentType,
    required String encoded,
    required int expectedAmountSats,
    int? feeLimitSats,
    required String backendType,
  }) async {
    if (_connection == null) throw StateError('Database not connected.');
    final latestResult = await _connection!.query(
      '''SELECT * FROM outgoing_payment_attempts
         WHERE offer_id = @offer_id AND purpose = @purpose
         ORDER BY generation DESC LIMIT 1''',
      substitutionValues: {'offer_id': offerId, 'purpose': purpose},
    );
    final paymentHash = paymentType == OutgoingPaymentType.bolt11
        ? _invoicePaymentHash(encoded)
        : null;
    var generation = 0;
    if (latestResult.isNotEmpty) {
      final latest = _mapRowToOutgoingPaymentAttempt(latestResult.first);
      if (latest.paymentType == paymentType &&
          latest.encoded == encoded &&
          (latest.state != OutgoingPaymentAttemptState.failed ||
              paymentType == OutgoingPaymentType.bolt11 ||
              latest.offerStateRevision == offerStateRevision)) {
        _validateOutgoingPaymentAttempt(
          latest,
          expectedAmountSats: expectedAmountSats,
          feeLimitSats: feeLimitSats,
          backendType: backendType,
        );
        return latest;
      }
      if (latest.state != OutgoingPaymentAttemptState.failed) {
        throw StateError(
          'Cannot replace a ${latest.state.name} outgoing payment attempt',
        );
      }
      generation = latest.generation + 1;
    }

    // Never reuse a BOLT11 hash from a previous generation: a wallet lookup
    // cannot distinguish its old failure from a new in-flight submission.
    if (paymentHash != null && generation > 0) {
      final previous = await _connection!.query(
        "SELECT bolt11_invoice FROM outgoing_payment_attempts "
        "WHERE offer_id = @offer_id AND purpose = @purpose AND payment_type = 'bolt11'",
        substitutionValues: {'offer_id': offerId, 'purpose': purpose},
      );
      if (previous
          .any((row) => _invoicePaymentHash(row[0] as String) == paymentHash)) {
        throw StateError(
            'A failed BOLT11 payment requires a fresh payment hash');
      }
    }
    await _connection!.execute(
      '''INSERT INTO outgoing_payment_attempts (
           id, offer_id, purpose, generation, offer_state_revision, payment_type,
           bolt11_invoice, bolt12_offer, expected_amount_sats, fee_limit_sats,
           backend_type, payment_hash, state, created_at, updated_at
         ) VALUES (
           @id, @offer_id, @purpose, @generation, @offer_state_revision, @payment_type,
           @bolt11_invoice, @bolt12_offer, @expected_amount_sats, @fee_limit_sats,
           @backend_type, @payment_hash, 'prepared', @now, @now
         ) ON CONFLICT (offer_id, purpose, generation) DO NOTHING''',
      substitutionValues: {
        'id': id,
        'offer_id': offerId,
        'purpose': purpose,
        'generation': generation,
        'offer_state_revision': offerStateRevision,
        'payment_type': paymentType.name,
        'bolt11_invoice':
            paymentType == OutgoingPaymentType.bolt11 ? encoded : null,
        'bolt12_offer':
            paymentType == OutgoingPaymentType.bolt12 ? encoded : null,
        'expected_amount_sats': expectedAmountSats,
        'fee_limit_sats': feeLimitSats,
        'backend_type': backendType,
        'payment_hash': paymentHash,
        'now': DateTime.now().toUtc(),
      },
    );
    final result = await _connection!.query(
      '''SELECT * FROM outgoing_payment_attempts
         WHERE offer_id = @offer_id AND purpose = @purpose AND generation = @generation''',
      substitutionValues: {
        'offer_id': offerId,
        'purpose': purpose,
        'generation': generation,
      },
    );
    final attempt = _mapRowToOutgoingPaymentAttempt(result.single);
    if (attempt.paymentType != paymentType || attempt.encoded != encoded) {
      throw StateError(
        'A different outgoing payment attempt won the concurrent write',
      );
    }
    _validateOutgoingPaymentAttempt(
      attempt,
      expectedAmountSats: expectedAmountSats,
      feeLimitSats: feeLimitSats,
      backendType: backendType,
    );
    return attempt;
  }

  Future<List<OutgoingPaymentAttempt>> getOutgoingPaymentAttempts(
      String offerId) async {
    if (_connection == null) throw StateError('Database not connected.');
    final rows = await _connection!.query(
      '''SELECT * FROM outgoing_payment_attempts WHERE offer_id = @offer_id
         ORDER BY created_at DESC, generation DESC LIMIT 50''',
      substitutionValues: {'offer_id': offerId},
    );
    return rows.map(_mapRowToOutgoingPaymentAttempt).toList();
  }

  void _validateOutgoingPaymentAttempt(
    OutgoingPaymentAttempt attempt, {
    required int expectedAmountSats,
    required int? feeLimitSats,
    required String backendType,
  }) {
    if (attempt.expectedAmountSats != expectedAmountSats ||
        attempt.feeLimitSats != feeLimitSats ||
        attempt.backendType != backendType) {
      throw StateError(
        'Outgoing payment attempt ${attempt.id} parameters do not match persisted state: '
        'backend ${attempt.backendType} -> $backendType; '
        'amount ${attempt.expectedAmountSats} -> $expectedAmountSats sats; '
        'fee limit ${attempt.feeLimitSats} -> $feeLimitSats sats. '
        'Reconcile the original backend before retrying; do not reset an unresolved attempt.',
      );
    }
  }

  String _invoicePaymentHash(String invoice) {
    final hashes = Bolt11PaymentRequest(invoice)
        .tags
        .where((tag) => tag.type == 'payment_hash')
        .map((tag) => tag.data.toString().toLowerCase());
    if (hashes.length != 1 ||
        !RegExp(r'^[0-9a-f]{64}$').hasMatch(hashes.single)) {
      throw StateError('Outgoing invoice has no valid payment hash');
    }
    return hashes.single;
  }

  /// Claims submission or records a result only for the observed revision.
  /// Terminal results are immutable; stale workers must reconcile again.
  Future<OutgoingPaymentAttempt> updateOutgoingPaymentAttempt(
    String id, {
    required OutgoingPaymentAttemptState state,
    required int expectedRevision,
    String? backendPaymentId,
    String? paymentHash,
    String? preimage,
    String? payerProof,
    int? feePaidSats,
    String? failureReason,
  }) async {
    if (_connection == null) throw StateError('Database not connected.');
    final now = DateTime.now().toUtc();
    final result = await _connection!.query(
      '''UPDATE outgoing_payment_attempts SET
           state = @state, revision = revision + 1,
           backend_payment_id = COALESCE(@backend_payment_id, backend_payment_id),
           payment_hash = COALESCE(@payment_hash, payment_hash),
           preimage = COALESCE(@preimage, preimage),
           payer_proof = COALESCE(@payer_proof, payer_proof),
           fee_paid_sats = COALESCE(@fee_paid_sats, fee_paid_sats),
           failure_reason = CASE
             WHEN @state = 'succeeded' THEN NULL
             ELSE COALESCE(@failure_reason, failure_reason)
           END,
           updated_at = @now,
           settled_at = CASE WHEN @state = 'succeeded' THEN COALESCE(settled_at, @now) ELSE settled_at END
         WHERE id = @id AND revision = @expected_revision
           AND state NOT IN ('succeeded', 'failed')
           AND (@state <> 'submitted' OR (state = 'prepared' AND (EXISTS (
             SELECT 1 FROM offers o WHERE o.id = offer_id
               AND o.state_revision = offer_state_revision
           ) OR EXISTS (
             SELECT 1 FROM taker_bonds b WHERE b.state = 'refunding'
               AND purpose = '$bondRefundPurpose' || b.payment_hash
           ))))
           AND @state <> 'prepared'
         RETURNING *''',
      substitutionValues: {
        'id': id,
        'state': state.name,
        'expected_revision': expectedRevision,
        'backend_payment_id': backendPaymentId,
        'payment_hash': paymentHash,
        'preimage': preimage,
        'payer_proof': payerProof,
        'fee_paid_sats': feePaidSats,
        'failure_reason': failureReason,
        'now': now,
      },
    );
    if (result.isEmpty)
      throw StateError(
          'Outgoing payment attempt $id changed; reconcile before continuing');
    return _mapRowToOutgoingPaymentAttempt(result.single);
  }

  OutgoingPaymentAttempt _mapRowToOutgoingPaymentAttempt(
    PostgreSQLResultRow row,
  ) {
    final map = row.toColumnMap();
    return OutgoingPaymentAttempt(
      id: map['id'].toString(),
      offerId: map['offer_id'].toString(),
      purpose: map['purpose'] as String,
      generation: map['generation'] as int,
      revision: map['revision'] as int,
      offerStateRevision: map['offer_state_revision'] as int,
      paymentType:
          OutgoingPaymentType.values.byName(map['payment_type'] as String),
      bolt11Invoice: map['bolt11_invoice'] as String?,
      bolt12Offer: map['bolt12_offer'] as String?,
      expectedAmountSats: map['expected_amount_sats'] as int,
      feeLimitSats: map['fee_limit_sats'] as int?,
      backendType: map['backend_type'] as String,
      backendPaymentId: map['backend_payment_id'] as String?,
      state: OutgoingPaymentAttemptState.values.byName(map['state'] as String),
      paymentHash: map['payment_hash'] as String?,
      preimage: map['preimage'] as String?,
      payerProof: map['payer_proof'] as String?,
      feePaidSats: map['fee_paid_sats'] as int?,
      failureReason: map['failure_reason'] as String?,
      createdAt: map['created_at'] as DateTime,
      updatedAt: map['updated_at'] as DateTime,
      settledAt: map['settled_at'] as DateTime?,
    );
  }

  Future<void> _ensureLogAuditTable() async {
    if (_connection == null) throw StateError('Database not connected.');
    await _connection!.execute('''
      CREATE TABLE IF NOT EXISTS log_audit (
        id BIGSERIAL PRIMARY KEY,
        offer_id TEXT,
        action TEXT NOT NULL,
        level TEXT NOT NULL,
        logger_name TEXT NOT NULL,
        message TEXT NOT NULL,
        error TEXT,
        stack_trace TEXT,
        metadata JSONB,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );
    ''');
    // Audit fetch is `WHERE offer_id = ? ORDER BY created_at DESC, id DESC`.
    // Composite covers the filter + ordering; supersedes the plain offer_id idx.
    await _connection!.execute('''
      CREATE INDEX IF NOT EXISTS idx_log_audit_offer_created
        ON log_audit (offer_id, created_at DESC, id DESC);
    ''');
    await _connection!.execute('''
      DROP INDEX IF EXISTS idx_log_audit_offer_id;
    ''');
    await _connection!.execute('''
      CREATE INDEX IF NOT EXISTS idx_log_audit_action ON log_audit (action);
    ''');
    await _connection!.execute("""
      UPDATE log_audit
      SET offer_id = NULL
      WHERE offer_id IS NOT NULL
        AND offer_id !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\$';
    """);
    _auditTableReady = true;
    AppLogger.info('log_audit table checked/created.',
        action: 'database.schema.log_audit.ready');
  }

  Future<void> _ensureOfferStateHistoryTable() async {
    if (_connection == null) throw StateError('Database not connected.');
    await _connection!.execute('''
      CREATE TABLE IF NOT EXISTS offer_state_history (
        id BIGSERIAL PRIMARY KEY,
        offer_id UUID NOT NULL,
        from_state TEXT,
        to_state TEXT NOT NULL,
        trigger_type TEXT NOT NULL,
        event TEXT,
        actor TEXT,
        actor_pubkey TEXT,
        metadata JSONB,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );
    ''');
    // Per-offer chronological read: WHERE offer_id = ? ORDER BY created_at, id.
    await _connection!.execute('''
      CREATE INDEX IF NOT EXISTS idx_offer_state_history_offer
        ON offer_state_history (offer_id, created_at, id);
    ''');
    _stateHistoryTableReady = true;
    AppLogger.info('offer_state_history table checked/created.',
        action: 'database.schema.offer_state_history.ready');
  }

  /// Populate the dispute timestamp for rows created before the generic flow
  /// started stamping it. Transition history identifies resolved disputes too,
  /// while the current-state check covers active legacy rows without history.
  Future<void> _backfillDisputeAt() async {
    if (_connection == null) throw StateError('Database not connected.');
    const disputeStates = [
      'securingDispute',
      'dispute',
      'refundingMaker',
      'payingMaker',
    ];
    // `execute` uses postgres.dart's simple-query protocol, which renders a
    // Dart List as an unquoted `{...}` array literal. Use the extended/bound
    // query path so the TEXT[] parameter reaches PostgreSQL correctly.
    await _connection!.query(
      '''
        UPDATE offers AS o
        SET dispute_at = COALESCE(
          (
            SELECT MIN(h.created_at)
            FROM offer_state_history AS h
            WHERE h.offer_id = o.id
              AND h.to_state = ANY(CAST(@dispute_states AS TEXT[]))
          ),
          o.updated_at,
          o.created_at
        )
        WHERE o.dispute_at IS NULL
          AND (
            o.status = ANY(CAST(@dispute_states AS TEXT[]))
            OR EXISTS (
              SELECT 1
              FROM offer_state_history AS h
              WHERE h.offer_id = o.id
                AND h.to_state = ANY(CAST(@dispute_states AS TEXT[]))
            )
          )
      ''',
      substitutionValues: {'dispute_states': disputeStates},
    );
    await _connection!.execute('''
      CREATE INDEX IF NOT EXISTS idx_offers_dispute_at
        ON offers (dispute_at DESC, created_at DESC)
        WHERE dispute_at IS NOT NULL;
    ''');
  }

  /// Append one transition row. Best-effort: never throws into the caller's
  /// main flow (a history write must not fail an offer transition).
  Future<void> _recordStateTransition({
    required String offerId,
    required String? fromState,
    required String toState,
    StateTransitionMeta? meta,
  }) async {
    if (!recordStateHistory) return;
    if (_connection == null || _connection!.isClosed) return;
    final m = meta ?? StateTransitionMeta.auto;
    try {
      if (!_stateHistoryTableReady) {
        await _ensureOfferStateHistoryTable();
      }
      await _connection!.execute(
        '''
          INSERT INTO offer_state_history
            (offer_id, from_state, to_state, trigger_type, event, actor, actor_pubkey, metadata)
          VALUES
            (@offer_id, @from_state, @to_state, @trigger_type, @event, @actor, @actor_pubkey, CAST(@metadata AS JSONB))
        ''',
        substitutionValues: {
          'offer_id': offerId,
          'from_state': fromState,
          'to_state': toState,
          'trigger_type': m.trigger,
          'event': m.event,
          'actor': m.actor,
          'actor_pubkey': m.actorPubkey,
          'metadata': m.extra == null ? null : jsonEncode(m.extra),
        },
      );
    } catch (e) {
      AppLogger.warning('Failed to record offer_state_history for $offerId: $e',
          offerId: offerId);
    }
  }

  /// Public entry point for recording a transition the flow engine performed
  /// outside the status-update methods (e.g. the genesis funded entry, which is
  /// an INSERT rather than an UPDATE). No-op unless [recordStateHistory] is on.
  Future<void> recordOfferTransition({
    required String offerId,
    required String? fromState,
    required String toState,
    StateTransitionMeta? meta,
  }) =>
      _recordStateTransition(
          offerId: offerId, fromState: fromState, toState: toState, meta: meta);

  /// Chronological transition history for an offer (oldest first).
  Future<List<Map<String, dynamic>>> getOfferStateHistory(
      String offerId) async {
    if (_connection == null) throw StateError('Database not connected.');
    final rows = await _connection!.query(
      '''
        SELECT from_state, to_state, trigger_type, event, actor, actor_pubkey, metadata, created_at
        FROM offer_state_history
        WHERE offer_id = @offer_id
        ORDER BY created_at, id
      ''',
      substitutionValues: {'offer_id': offerId},
    );
    return rows
        .map((r) => {
              'from_state': r[0],
              'to_state': r[1],
              'trigger_type': r[2],
              'event': r[3],
              'actor': r[4],
              'actor_pubkey': r[5],
              'metadata': r[6],
              'created_at': (r[7] as DateTime?)?.toUtc().toIso8601String(),
            })
        .toList();
  }

  Future<void> _ensureTelegramOfferMessagesTable() async {
    if (_connection == null) throw StateError('Database not connected.');
    await _connection!.execute('''
      CREATE TABLE IF NOT EXISTS telegram_offer_messages (
        offer_id UUID NOT NULL,
        chat_id TEXT NOT NULL,
        message_id BIGINT NOT NULL,
        message_text TEXT NOT NULL,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        PRIMARY KEY (offer_id, chat_id)
      );
    ''');
    // Rows are retry data, including long-running disputes. Only successful
    // reconciliation removes them; age alone is not proof of remote cleanup.
    AppLogger.info('telegram_offer_messages table checked/created.',
        action: 'database.schema.telegram_offer_messages.ready');
  }

  Future<void> saveTelegramOfferMessage({
    required String offerId,
    required String chatId,
    required int messageId,
    required String messageText,
  }) async {
    if (_connection == null) throw StateError('Database not connected.');
    await _connection!.execute(
      '''
        INSERT INTO telegram_offer_messages (offer_id, chat_id, message_id, message_text)
        VALUES (@offer_id, @chat_id, @message_id, @message_text)
        ON CONFLICT (offer_id, chat_id)
        DO UPDATE SET message_id = @message_id, message_text = @message_text
      ''',
      substitutionValues: {
        'offer_id': offerId,
        'chat_id': chatId,
        'message_id': messageId,
        'message_text': messageText,
      },
    );
  }

  Future<List<TelegramOfferMessage>> getTelegramOfferMessages(
      String offerId) async {
    if (_connection == null) throw StateError('Database not connected.');
    final results = await _connection!.query(
      'SELECT chat_id, message_id, message_text FROM telegram_offer_messages WHERE offer_id = @offer_id',
      substitutionValues: {'offer_id': offerId},
    );
    return results
        .map((row) => TelegramOfferMessage(
              offerId: offerId,
              chatId: row[0] as String,
              messageId: row[1] as int,
              messageText: row[2] as String,
            ))
        .toList();
  }

  Future<void> deleteTelegramOfferMessages(String offerId) async {
    if (_connection == null) throw StateError('Database not connected.');
    await _connection!.execute(
      'DELETE FROM telegram_offer_messages WHERE offer_id = @offer_id',
      substitutionValues: {'offer_id': offerId},
    );
  }

  /// Existing message references plus committed terminal state are durable
  /// cleanup work. Keyset pagination keeps failed old messages from starving
  /// later offers without introducing a second source of lifecycle state.
  Future<List<String>> getTelegramCleanupOfferIds(
      {String? afterId, int limit = 100}) async {
    if (_connection == null) throw StateError('Database not connected.');
    final rows = await _connection!.query('''
      SELECT DISTINCT m.offer_id
      FROM telegram_offer_messages m JOIN offers o ON o.id = m.offer_id
      WHERE o.status IN ('cancelled', 'expired', 'takerPaid', 'refundedMaker')
        ${afterId == null ? '' : 'AND m.offer_id > @after_id::uuid'}
      ORDER BY m.offer_id LIMIT @limit
    ''', substitutionValues: {
      if (afterId != null) 'after_id': afterId,
      'limit': limit.clamp(1, 100),
    });
    return rows.map((row) => row[0] as String).toList();
  }

  /// Compare-and-delete: a late cleanup must never erase a newer notification
  /// saved for this offer/chat while its HTTP request was still pending.
  Future<void> deleteTelegramOfferMessage(TelegramOfferMessage message) async {
    if (_connection == null) throw StateError('Database not connected.');
    await _connection!.execute('''
      DELETE FROM telegram_offer_messages
      WHERE offer_id = @offer_id AND chat_id = @chat_id AND message_id = @message_id
    ''', substitutionValues: {
      'offer_id': message.offerId,
      'chat_id': message.chatId,
      'message_id': message.messageId,
    });
  }

  Future<void> insertAuditLog({
    required String level,
    required String loggerName,
    required String message,
    required String action,
    String? offerId,
    String? error,
    String? stackTrace,
    Map<String, dynamic>? metadata,
  }) async {
    if (_connection == null || _connection!.isClosed) {
      return;
    }
    if (!_auditTableReady) {
      await _ensureLogAuditTable();
    }

    final normalizedOfferId = _normalizeOfferId(offerId);

    await _connection!.execute(
      '''
        INSERT INTO log_audit (offer_id, action, level, logger_name, message, error, stack_trace, metadata, created_at)
        VALUES (@offer_id, @action, @level, @logger_name, @message, @error, @stack_trace, CAST(@metadata AS JSONB), @created_at)
      ''',
      substitutionValues: {
        'offer_id': normalizedOfferId,
        'action': action,
        'level': level,
        'logger_name': loggerName,
        'message': message,
        'error': error,
        'stack_trace': stackTrace,
        'metadata': metadata == null ? null : jsonEncode(metadata),
        'created_at': DateTime.now().toUtc(),
      },
    );
  }

  String? _normalizeOfferId(String? candidate) {
    if (candidate == null) {
      return null;
    }
    final trimmed = candidate.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    return _uuidLikePattern.hasMatch(trimmed) ? trimmed : null;
  }

  Future<Offer> createOffer(Offer offer) async {
    if (_connection == null) throw StateError('Database not connected.');

    final now = DateTime.now().toUtc();
    await _connection!.execute(
      '''
        INSERT INTO offers (id, amount_sats, maker_fees, taker_fees, maker_pubkey, blik_code, blik_received_at, hold_invoice_payment_hash, hold_invoice_preimage, status, created_at, updated_at, fiat_amount, fiat_currency, category, premium_percent, client_version, bank, banks)
        VALUES (@id, @amount_sats, @maker_fees, @taker_fees, @maker_pubkey, @blik_code, @blik_received_at, @hold_invoice_payment_hash, @hold_invoice_preimage, @status, @created_at, @updated_at, @fiat_amount, @fiat_currency, @category, @premium_percent, @client_version, @bank, @banks)
      ''',
      substitutionValues: {
        'id': offer.id,
        'amount_sats': offer.amountSats,
        'maker_fees': offer.makerFees,
        'taker_fees': offer.takerFees,
        'maker_pubkey': offer.makerPubkey,
        'blik_code': offer.blikCode,
        'blik_received_at': offer.blikReceivedAt?.toUtc(),
        'hold_invoice_payment_hash': offer.holdInvoicePaymentHash,
        'hold_invoice_preimage': offer.holdInvoicePreimage,
        'status': offer.status.name,
        'created_at': offer.createdAt.toUtc(),
        'updated_at': now,
        'fiat_amount': offer.fiatAmount,
        'fiat_currency': offer.fiatCurrency,
        'category': offer.category?.name,
        'premium_percent': offer.premiumPercent,
        'client_version': offer.clientVersion,
        'bank': offer.bankId,
        'banks': offer.isMultiBank ? offer.acceptedBankIds.join(',') : null,
      },
    );
    return offer.copyWith(updatedAt: now);
  }

  Future<Offer?> getOfferById(String id) async {
    if (_connection == null) throw StateError('Database not connected.');
    final results = await _connection!.query(
      'SELECT * FROM offers WHERE id = @id LIMIT 1',
      substitutionValues: {'id': id},
    );
    if (results.isEmpty) return null;
    return _mapRowToOffer(results.first);
  }

  Future<Offer?> getOfferByPaymentHash(String paymentHash) async {
    if (_connection == null) throw StateError('Database not connected.');
    final results = await _connection!.query(
      'SELECT * FROM offers WHERE hold_invoice_payment_hash = @paymentHash LIMIT 1',
      substitutionValues: {'paymentHash': paymentHash},
    );
    if (results.isEmpty) return null;
    return _mapRowToOffer(results.first);
  }

  Future<List<Offer>> getOffersByStatus(OfferStatus status,
      {int limit = 50, int offset = 0}) async {
    if (_connection == null) throw StateError('Database not connected.');
    final results = await _connection!.query(
      'SELECT * FROM offers WHERE status = @status ORDER BY created_at DESC LIMIT @limit OFFSET @offset',
      substitutionValues: {
        'status': status.name,
        'limit': limit,
        'offset': offset,
      },
    );
    return results.map(_mapRowToOffer).toList();
  }

  // ─── YAML flow persistence ──────────────────────────────────────────
  // These operate on raw state strings because flow states are not enum-bound.
  // GenericOfferFlow decides which fields to set/clear; the DB applies them.

  Future<List<Offer>> getOffersByRawStatus(String status,
      {int limit = 1000, int offset = 0}) async {
    if (_connection == null) throw StateError('Database not connected.');
    final results = await _connection!.query(
      'SELECT * FROM offers WHERE status = @status ORDER BY created_at DESC LIMIT @limit OFFSET @offset',
      substitutionValues: {
        'status': status,
        'limit': limit,
        'offset': offset,
      },
    );
    return results.map(_mapRowToOffer).toList();
  }

  /// All offers whose raw status is NOT one of [terminalStatuses]. Used by the
  /// generic startup sweep to re-arm timers.
  Future<List<Offer>> getOffersNotInRawStatuses(List<String> terminalStatuses,
      {int limit = 5000, DateTime? beforeCreatedAt, String? beforeId}) async {
    if (_connection == null) throw StateError('Database not connected.');
    final hasCursor =
        beforeCreatedAt != null && beforeId != null && beforeId.isNotEmpty;
    final results = await _connection!.query(
      'SELECT * FROM offers WHERE NOT (status = ANY(CAST(@terminals AS TEXT[]))) '
      '${hasCursor ? 'AND (created_at, id) < (@before_created_at, CAST(@before_id AS UUID)) ' : ''}'
      'ORDER BY created_at DESC, id DESC LIMIT @limit',
      substitutionValues: {
        'terminals': terminalStatuses,
        'limit': limit,
        if (hasCursor) ...{
          'before_created_at': beforeCreatedAt.toUtc(),
          'before_id': beforeId,
        },
      },
    );
    return results.map(_mapRowToOffer).toList();
  }

  /// Atomic compare-and-set on a raw status string. Applies any provided field
  /// updates; when [clearTakerFields] is set, clears the taker/code/timestamp
  /// columns (used by revert-to-open and terminal transitions).
  /// [preserveCodeOnClear] keeps `blik_code` through such a clear — for flows
  /// where the code belongs to the maker (e.g. TWINT), not the taker.
  /// [bondDecision] is applied to the previous taker's bond, and [holdBondHash]
  /// marks a pending bond as held, both atomically with the offer update. So is
  /// the note, with [abandoned], that the previous taker gave the offer up.
  /// Assigning a taker fails while they have another open reservation.
  Future<bool> updateOfferRawStatusIfCurrent(
    String id,
    String newStatus, {
    List<String>? expectedCurrentStatuses,
    int? expectedStateRevision,
    OutgoingPaymentAttempt? expectedPaymentAttempt,
    String? expectedTakerPubkey,
    String? takerPubkey,
    String? code,
    String? takerInvoice,
    String? takerOffer,
    String? makerRefundInvoice,
    String? makerRefundOffer,
    String? makerRefundPaymentHash,
    DateTime? reservedAt,
    DateTime? codeReceivedAt,
    DateTime? takerChargedAt,
    DateTime? makerConfirmedAt,
    DateTime? settledAt,
    DateTime? takerPaidAt,
    DateTime? disputeAt,
    int? takerFees,
    int? takerInvoiceFees,
    String? failureReason,
    String? takerBank,
    bool clearTakerFields = false,
    bool preserveCodeOnClear = false,
    StateTransitionMeta? transitionMeta,
    TakerBondDecision? bondDecision,
    String? holdBondHash,
    bool abandoned = false,
  }) async {
    if (_connection == null) throw StateError('Database not connected.');
    if (takerInvoice != null && takerOffer != null) {
      throw ArgumentError('Exactly one taker payout instruction is allowed');
    }
    if (makerRefundOffer != null && makerRefundPaymentHash != null) {
      throw ArgumentError('BOLT12 refund offers have no BOLT11 payment hash');
    }
    if (makerRefundInvoice != null && makerRefundOffer != null) {
      throw ArgumentError('Exactly one maker refund instruction is allowed');
    }
    final now = DateTime.now().toUtc();
    final params = <String, dynamic>{
      'id': id,
      'status': newStatus,
      'updated_at': now,
    };
    final set = <String>[
      'status = @status',
      'updated_at = @updated_at',
      'state_revision = state_revision + 1'
    ];

    void put(String col, String key, dynamic value) {
      params[key] = value;
      set.add('$col = @$key');
    }

    if (clearTakerFields) {
      // NULL the taker-owned columns, except those this same write explicitly
      // sets — a transition may clear the taker AND write fresh values in one
      // atomic update (e.g. enter_new_twint: clear_taker_fields + set_new_code
      // + stamp_code_received_at). Explicit updates below always win.
      set.addAll([
        if (takerPubkey == null) 'taker_pubkey = NULL',
        // A multi-bank offer goes back to its maker's first-choice bank.
        if (takerBank == null) 'taker_bank = NULL',
        if (reservedAt == null) 'reserved_at = NULL',
        // In maker-provides-code flows (preserveCodeOnClear) the code and its
        // issued-at stamp belong to the maker and survive the clear.
        if (code == null && !preserveCodeOnClear) 'blik_code = NULL',
        if (takerInvoice == null && takerOffer == null) 'taker_invoice = NULL',
        if (takerInvoiceFees == null) 'taker_invoice_fees = NULL',
        if (codeReceivedAt == null && !preserveCodeOnClear)
          'blik_received_at = NULL',
        if (takerChargedAt == null) 'taker_charged_at = NULL',
        if (disputeAt == null) 'dispute_at = NULL',
        'dispute_escalation_reason = NULL',
      ]);
    }
    if (takerPubkey != null) put('taker_pubkey', 'taker_pubkey', takerPubkey);
    if (takerBank != null) put('taker_bank', 'taker_bank', takerBank);
    if (code != null) put('blik_code', 'blik_code', code);
    if (takerInvoice != null) {
      put('taker_invoice', 'taker_invoice', takerInvoice);
    }
    if (takerOffer != null) {
      put('taker_invoice', 'taker_invoice', takerOffer);
    }
    if (makerRefundInvoice != null) {
      put('maker_refund_invoice', 'maker_refund_invoice', makerRefundInvoice);
    }
    if (makerRefundOffer != null) {
      put('maker_refund_invoice', 'maker_refund_invoice', makerRefundOffer);
      put('maker_refund_payment_hash', 'maker_refund_payment_hash', null);
    }
    if (makerRefundPaymentHash != null) {
      put('maker_refund_payment_hash', 'maker_refund_payment_hash',
          makerRefundPaymentHash);
    }
    if (reservedAt != null) {
      put('reserved_at', 'reserved_at', reservedAt.toUtc());
    }
    if (codeReceivedAt != null) {
      put('blik_received_at', 'blik_received_at', codeReceivedAt.toUtc());
    }
    if (takerChargedAt != null) {
      params['taker_charged_at'] = takerChargedAt.toUtc();
      set.add(
          'taker_charged_at = COALESCE(taker_charged_at, @taker_charged_at)');
    }
    if (makerConfirmedAt != null) {
      put('maker_confirmed_at', 'maker_confirmed_at', makerConfirmedAt);
    }
    if (settledAt != null) put('settled_at', 'settled_at', settledAt);
    if (takerPaidAt != null) put('taker_paid_at', 'taker_paid_at', takerPaidAt);
    if (takerFees != null) put('taker_fees', 'taker_fees', takerFees);
    if (takerInvoiceFees != null) {
      put('taker_invoice_fees', 'taker_invoice_fees', takerInvoiceFees);
    }
    if (failureReason != null) {
      put('taker_payment_failure_reason', 'taker_payment_failure_reason',
          failureReason);
    }
    if (disputeAt != null) {
      params['dispute_at'] = disputeAt.toUtc();
      set.add('dispute_at = COALESCE(dispute_at, @dispute_at)');
    }

    final where = <String>['id = @id'];
    if (expectedStateRevision != null) {
      params['expected_state_revision'] = expectedStateRevision;
      where.add('state_revision = @expected_state_revision');
    }
    if (expectedPaymentAttempt != null) {
      params.addAll({
        'attempt_id': expectedPaymentAttempt.id,
        'attempt_revision': expectedPaymentAttempt.revision,
        'attempt_purpose': expectedPaymentAttempt.purpose,
      });
      where.add("""EXISTS (
        SELECT 1 FROM outgoing_payment_attempts a
        WHERE a.id = @attempt_id AND a.offer_id = @id
          AND a.purpose = @attempt_purpose AND a.revision = @attempt_revision
          AND a.state IN ('succeeded', 'failed')
          AND NOT EXISTS (
            SELECT 1 FROM outgoing_payment_attempts newer
            WHERE newer.offer_id = a.offer_id AND newer.purpose = a.purpose
              AND newer.generation > a.generation
          )
      )""");
    }
    if (expectedCurrentStatuses != null && expectedCurrentStatuses.isNotEmpty) {
      params['expected_current_statuses'] = expectedCurrentStatuses;
      where.add('status = ANY(CAST(@expected_current_statuses AS TEXT[]))');
    }
    if (expectedTakerPubkey != null) {
      params['expected_taker_pubkey'] = expectedTakerPubkey;
      where.add('taker_pubkey = @expected_taker_pubkey');
    }
    if (takerPubkey != null && openReservationStates.contains(newStatus)) {
      params['open_reservation_states'] = openReservationStates;
      where.add('''NOT EXISTS (SELECT 1 FROM offers AS other
        WHERE other.taker_pubkey = @taker_pubkey AND other.id <> @id
          AND other.status = ANY(CAST(@open_reservation_states AS TEXT[])))''');
    }

    var bondCte = '';
    if (bondDecision != null) {
      bondCte = _bondDecisionCte(bondDecision);
      params['bond_reason'] =
          '${transitionMeta?.event ?? transitionMeta?.trigger ?? 'auto'}'
          ' -> $newStatus';
    } else if (holdBondHash != null) {
      params['bond_hash'] = holdBondHash;
      where.add("EXISTS (SELECT 1 FROM taker_bonds "
          "WHERE payment_hash = @bond_hash AND state = 'pending')");
      bondCte = """, bond AS (
            UPDATE taker_bonds AS b
            SET state = 'held', held_at = NOW(), updated_at = NOW()
            FROM updated
            WHERE b.payment_hash = @bond_hash AND b.state = 'pending'
          )""";
    }
    if (abandoned) {
      // Sees the bond as it was before this statement changes it.
      bondCte += """, abandonment AS (
            INSERT INTO taker_abandonments (offer_id, taker_pubkey, bond_hash)
            SELECT @id, old_taker, (
              SELECT payment_hash FROM taker_bonds
              WHERE offer_id = @id AND taker_pubkey = old_taker
                AND state = 'held' LIMIT 1)
            FROM updated WHERE old_taker IS NOT NULL
          )""";
    }

    // Keep the compare-and-set, its audit row and the bond decision in one SQL
    // statement: if one part fails, PostgreSQL rolls back all of them.
    // The CTE also captures from_state from the same statement snapshot, so a
    // concurrent decision cannot create a misleading audit entry.
    if (recordStateHistory || bondCte.isNotEmpty) {
      final meta = transitionMeta ?? StateTransitionMeta.auto;
      if (recordStateHistory) {
        params.addAll({
          'history_trigger': meta.trigger,
          'history_event': meta.event,
          'history_actor': meta.actor,
          'history_actor_pubkey': meta.actorPubkey,
          'history_metadata':
              meta.extra == null ? null : jsonEncode(meta.extra),
        });
      }
      final result = await _connection!.query(
        """
          WITH updated AS (
            UPDATE offers AS o SET ${set.join(', ')}
            FROM (
              SELECT status AS old_status, taker_pubkey AS old_taker
              FROM offers WHERE id = @id
            ) AS prev
            WHERE ${where.join(' AND ')}
            RETURNING prev.old_status, prev.old_taker
          )$bondCte
          ${recordStateHistory ? """INSERT INTO offer_state_history
            (offer_id, from_state, to_state, trigger_type, event, actor, actor_pubkey, metadata)
          SELECT
            @id, old_status, @status, @history_trigger, @history_event,
            @history_actor, @history_actor_pubkey,
            CAST(@history_metadata AS JSONB)
          FROM updated
          RETURNING 1""" : 'SELECT 1 FROM updated'}
        """,
        substitutionValues: params,
      );
      return result.length == 1;
    }
    final result = await _connection!.query(
      'UPDATE offers SET ${set.join(', ')} WHERE ${where.join(' AND ')}',
      substitutionValues: params,
    );
    return result.affectedRowCount == 1;
  }

  // Fetch active offers where the user is either maker or taker
  Future<List<Offer>> getMyActiveOffers(String userPubkey) async {
    await connect(); // Ensure connection is open
    if (_connection == null)
      throw StateError(
          'Database not connected.'); // Should not happen after connect() but keep for safety
    // Define "active" statuses (exclude terminal/cancelled states)
    final activeStatuses = [
      OfferStatus.created,
      OfferStatus.funded,
      OfferStatus.reserved,
      OfferStatus.blikReceived,
      OfferStatus.blikSentToMaker,
      OfferStatus.expiredBlik,
      OfferStatus.expiredSentBlik,
      OfferStatus.takerCharged,
      OfferStatus.invalidBlik,
      OfferStatus.conflict,
      OfferStatus.makerConfirmed,
      OfferStatus.payingTaker,
      OfferStatus.takerPaymentFailed,
      OfferStatus.takerPaid,
      OfferStatus.dispute,
      OfferStatus.refundingMaker,
    ].map((status) => status.name).toList()
      // These intermediate YAML states are intentionally not OfferStatus enum
      // values, but must survive client restarts while coordinator work runs.
      ..addAll(const ['securingDispute', 'payingMaker']);

    final results = await _connection!.query(
      '''
         SELECT * FROM offers
         WHERE (maker_pubkey = @userPubkey OR taker_pubkey = @userPubkey)
         AND status = ANY(CAST(@activeStatuses AS TEXT[]))
         ORDER BY created_at DESC
       ''',
      substitutionValues: {
        'userPubkey': userPubkey,
        'activeStatuses': activeStatuses,
      },
    );
    return results.map(_mapRowToOffer).toList();
  }

  /// Coordinator dispute history, including cases that have already reached a
  /// terminal payout/refund state. This is never exposed to participants.
  Future<List<Offer>> getDisputedOffers({
    int limit = 25,
    DateTime? beforeDisputeAt,
    DateTime? beforeCreatedAt,
    String? beforeId,
  }) async {
    await connect();
    if (_connection == null) throw StateError('Database not connected.');
    final safeLimit = limit.clamp(1, 50).toInt();
    final hasCursor = beforeDisputeAt != null &&
        beforeCreatedAt != null &&
        beforeId != null &&
        beforeId.isNotEmpty;
    const currentDisputeStates = [
      'securingDispute',
      'dispute',
      'refundingMaker',
      'payingMaker',
    ];
    final results = await _connection!.query(
      '''
        SELECT o.*,
               COALESCE(o.dispute_at, o.updated_at, o.created_at) AS list_dispute_at
        FROM offers AS o
        WHERE (o.dispute_at IS NOT NULL
               OR o.status = ANY(CAST(@dispute_states AS TEXT[])))
        ${hasCursor ? 'AND (COALESCE(o.dispute_at, o.updated_at, o.created_at), o.created_at, o.id) < (@before_dispute_at, @before_created_at, CAST(@before_id AS UUID))' : ''}
        ORDER BY COALESCE(o.dispute_at, o.updated_at, o.created_at) DESC,
                 o.created_at DESC,
                 o.id DESC
        LIMIT @limit
      ''',
      substitutionValues: {
        'limit': safeLimit,
        'dispute_states': currentDisputeStates,
        if (hasCursor) ...{
          'before_dispute_at': beforeDisputeAt.toUtc(),
          'before_created_at': beforeCreatedAt.toUtc(),
          'before_id': beforeId,
        },
      },
    );
    return results.map((row) {
      final offer = _mapRowToOffer(row);
      if (offer.disputeAt != null) return offer;
      final effective = row.toColumnMap()['list_dispute_at'] as DateTime;
      return offer.copyWith(disputeAt: effective.toLocal());
    }).toList(growable: false);
  }

  /// Get all offers from the last hours for rebroadcasting to Nostr
  Future<List<Offer>> getOffersFromLastHours() async {
    if (_connection == null) throw StateError('Database not connected.');

    final twentyFourHoursAgo =
        DateTime.now().toUtc().subtract(Duration(hours: 12));

    final results = await _connection!.query(
      '''
         SELECT * FROM offers
         WHERE created_at >= @cutoff_time
         ORDER BY created_at DESC
       ''',
      substitutionValues: {
        'cutoff_time': twentyFourHoursAgo,
      },
    );
    return results.map(_mapRowToOffer).toList();
  }

  Offer _mapRowToOffer(PostgreSQLResultRow row) {
    final map = row.toColumnMap();
    OfferCategory? parseCategory(dynamic raw) {
      if (raw is! String || raw.trim().isEmpty) return null;
      try {
        return OfferCategory.values.byName(raw);
      } catch (_) {
        return null;
      }
    }

    final takerPayment = map['taker_invoice'] as String?;
    final makerRefundPayment = map['maker_refund_invoice'] as String?;
    return Offer(
      id: map['id'],
      amountSats: map['amount_sats'],
      makerFees: map['maker_fees'],
      makerPubkey: map['maker_pubkey'],
      coordinatorPubkey: map['coordinator_pubkey'] ?? '',
      holdInvoicePaymentHash: map['hold_invoice_payment_hash'],
      holdInvoicePreimage: map['hold_invoice_preimage'],
      // Generic (yaml-driven) flows store raw state strings that have no
      // OfferStatus value; keep the verbatim string in statusRaw and fall back
      // to the unknown sentinel for the enum view.
      status: () {
        try {
          return OfferStatus.values.byName(map['status'] as String);
        } catch (_) {
          return OfferStatus.unknown;
        }
      }(),
      statusRaw: map['status'] as String,
      stateRevision: map['state_revision'] as int,
      createdAt: (map['created_at'] as DateTime).toLocal(),
      fiatAmount: double.parse(map['fiat_amount']),
      fiatCurrency: map['fiat_currency'] ?? '?',
      takerPubkey: map['taker_pubkey'],
      takerInvoice:
          takerPayment != null && isBolt11(takerPayment) ? takerPayment : null,
      takerOffer: takerPayment != null && isBolt12Offer(takerPayment)
          ? takerPayment
          : null,
      makerRefundInvoice:
          makerRefundPayment != null && isBolt11(makerRefundPayment)
              ? makerRefundPayment
              : null,
      makerRefundOffer:
          makerRefundPayment != null && isBolt12Offer(makerRefundPayment)
              ? makerRefundPayment
              : null,
      makerRefundPaymentHash: map['maker_refund_payment_hash'],
      blikCode: map['blik_code'],
      updatedAt: (map['updated_at'] as DateTime?)?.toLocal(),
      reservedAt: (map['reserved_at'] as DateTime?)?.toLocal(),
      blikReceivedAt: (map['blik_received_at'] as DateTime?)?.toLocal(),
      makerConfirmedAt: (map['maker_confirmed_at'] as DateTime?)?.toLocal(),
      settledAt: (map['settled_at'] as DateTime?)?.toLocal(),
      disputeAt: (map['dispute_at'] as DateTime?)?.toLocal(),
      takerChargedAt: (map['taker_charged_at'] as DateTime?)?.toLocal(),
      disputeEscalationReason: () {
        final raw = map['dispute_escalation_reason'];
        if (raw is! String || raw.trim().isEmpty) return null;
        try {
          return DisputeEscalationReason.values.byName(raw);
        } catch (_) {
          return DisputeEscalationReason.unknown;
        }
      }(),
      takerPaidAt: (map['taker_paid_at'] as DateTime?)?.toLocal(),
      takerFees: map['taker_fees'],
      takerPaymentFailureReason: map['taker_payment_failure_reason'],
      category: parseCategory(map['category']),
      premiumPercent: () {
        final v = map['premium_percent'];
        if (v is num) return v.toDouble();
        if (v is String) return double.tryParse(v) ?? 0.0;
        return 0.0;
      }(),
      // `bank` column exists only after migration; older rows / other markets
      // return null via the column map. A multi-bank offer runs on the bank
      // its taker picked, else on the maker's first choice.
      bankId: (map['taker_bank'] as String?) ??
          (map.containsKey('bank') ? map['bank'] as String? : null),
      bankIds: () {
        final raw = map['banks'] as String?;
        if (raw == null || raw.trim().isEmpty) return const <String>[];
        final ids = [
          for (final s in raw.split(','))
            if (s.trim().isNotEmpty) s.trim(),
        ];
        return ids.length > 1 ? ids : const <String>[];
      }(),
      clientVersion: map['client_version'] as String?,
    );
  }
}
