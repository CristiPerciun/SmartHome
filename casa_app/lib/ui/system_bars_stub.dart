// Fuori dal web (nei test) non ci sono barre del telefono da colorare né spazi da lasciare.
import 'system_bars.dart';

SystemBars browserSystemBars() => NoSystemBars();
