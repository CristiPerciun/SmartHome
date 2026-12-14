// Fuori dal web (nei test) la sessione e le preferenze restano in memoria.
import 'session_store.dart';

SessionStore browserSessionStore() => MemorySessionStore();

PrefsStore browserPrefsStore() => MemoryPrefsStore();
