import 'package:flutter/material.dart';

import 'clinician/clinician_screens.dart';
import 'clinician/demo.dart';
import 'lang.dart';
import 'screens/consult_screen.dart';
import 'screens/home.dart';
import 'theme.dart';

void main() {
  // ?demo opens the clinician area with made-up patients already there.
  if (Uri.base.queryParameters.containsKey('demo')) loadDemo(appLang.value);
  // The examples follow the PT | EN switch, so an English demo reads in English.
  appLang.addListener(() {
    if (demoLoaded()) loadDemo(appLang.value);
  });
  runApp(const SymptomBridgeApp());
}

class SymptomBridgeApp extends StatelessWidget {
  const SymptomBridgeApp({super.key});

  @override
  Widget build(BuildContext context) => LangScope(
        child: MaterialApp(
          title: 'SymptomBridge',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          // ?caso=c01 (or e01 in English) opens that example in the
          // consultation, after the clinician sign-in. ?demo opens the
          // clinician sign-in with made-up patients. ?lang=en|pt picks the
          // language. Either way the home screen sits underneath, so back and
          // sign out always have somewhere to go.
          onGenerateInitialRoutes: (_) {
            final params = Uri.base.queryParameters;
            final caso = params['caso'];
            return [
              MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
              if (caso != null)
                MaterialPageRoute<void>(builder: (_) => ClinicianSignIn(then: ConsultScreen(exampleId: caso)))
              else if (params.containsKey('demo'))
                MaterialPageRoute<void>(builder: (_) => const ClinicianSignIn(then: ClinicianHome())),
            ];
          },
          onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
        ),
      );
}
