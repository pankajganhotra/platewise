int cmFromFtIn(int ft, int inch) => ((ft * 12 + inch) * 2.54).round();

int gramsFromLb(double lb) => (lb * 453.59237).round();

String fmtKg(int g) => '${(g / 1000).toStringAsFixed(1)} kg';
