package com.gymcapo.gym_capo

import io.flutter.embedding.android.FlutterFragmentActivity

// FlutterFragmentActivity (not FlutterActivity): the health plugin asks for
// Health Connect permissions with registerForActivityResult, which needs it.
class MainActivity : FlutterFragmentActivity()
