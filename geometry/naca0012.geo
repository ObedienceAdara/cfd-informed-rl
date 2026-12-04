// NACA 0012, chord 0.25 m, LE at (0,0), TE at (0.25,0). Units: metres.
// 2D mesh with boundary layer -> extruded one cell in Z for OpenFOAM.
// Open in Gmsh, then Mesh > 3D, then export as MSH 2.2 ASCII.

SetFactory("Built-in");

// ---------- parameters ----------
c      = 0.25;      // chord
span   = 1.0;       // extrusion length in Z (one cell)
nPts   = 100;       // points per surface (cosine spacing)

xIn  = -2.5;  xOut = 5.25;  yTop = 2.5;  yBot = -2.5;

hFar    = 0.05;     // max element size
hAirfoil= 0.001;    // surface size near the wall
hLE     = 0.00025;  // leading-edge size
hTE     = 0.00025;  // trailing-edge size
hWake   = 0.004;    // wake size (plan: 0.0025-0.005; 0.008 gives a lighter ~210k-cell baseline)

blFirst  = 3.0e-5;  // first cell height (y+ ~ 1 target, verify in CFD)
blRatio  = 1.15;
blLayers = 20;
// total thickness = first*(ratio^n - 1)/(ratio - 1)
blThick  = blFirst*(blRatio^blLayers - 1)/(blRatio - 1);

// ---------- airfoil (closed TE: -0.1036 coefficient) ----------
t = 0.12;
For i In {0:nPts}
  beta = Pi*i/nPts;
  x = 0.5*(1 - Cos(beta));
  yt = 5*t*(0.2969*Sqrt(x) - 0.1260*x - 0.3516*x^2 + 0.2843*x^3 - 0.1036*x^4);
  Point(100+i) = {x*c,  yt*c, 0, hAirfoil};
  If (i > 0 && i < nPts)
    Point(300+i) = {x*c, -yt*c, 0, hAirfoil};
  EndIf
EndFor
// LE = point 100, TE = point 100+nPts
Spline(5) = {100:(100+nPts)};
Spline(6) = {100, 301:(300+nPts-1), 100+nPts};

// ---------- outer domain ----------
Point(1) = {xIn,  yBot, 0, hFar};
Point(2) = {xOut, yBot, 0, hFar};
Point(3) = {xOut, yTop, 0, hFar};
Point(4) = {xIn,  yTop, 0, hFar};
Line(1) = {1, 2};   // bottom
Line(2) = {2, 3};   // outlet
Line(3) = {3, 4};   // top
Line(4) = {4, 1};   // inlet

Curve Loop(1) = {1, 2, 3, 4};
Curve Loop(2) = {5, -6};
Plane Surface(1) = {1, 2};   // fluid with airfoil hole

// ---------- size fields ----------
// A: distance from airfoil
Field[1] = Distance;
Field[1].CurvesList = {5, 6};
Field[1].Sampling = 400;
Field[2] = Threshold;
Field[2].InField = 1;
Field[2].SizeMin = hAirfoil;
Field[2].SizeMax = hFar;
Field[2].DistMin = 0.01;
Field[2].DistMax = 0.8;

// A: leading edge and trailing edge balls
Field[3] = Ball;
Field[3].XCenter = 0;  Field[3].YCenter = 0;  Field[3].ZCenter = 0;
Field[3].Radius = 0.01; Field[3].Thickness = 0.05;
Field[3].VIn = hLE;  Field[3].VOut = hFar;

Field[4] = Ball;
Field[4].XCenter = c;  Field[4].YCenter = 0;  Field[4].ZCenter = 0;
Field[4].Radius = 0.01; Field[4].Thickness = 0.05;
Field[4].VIn = hTE;  Field[4].VOut = hFar;

// C: wake box
Field[5] = Box;
Field[5].XMin = 0.20; Field[5].XMax = 3.0;
Field[5].YMin = -0.5; Field[5].YMax = 0.5;
Field[5].ZMin = -1;   Field[5].ZMax = 1;
Field[5].VIn = hWake; Field[5].VOut = hFar;
Field[5].Thickness = 0.8;

// B: boundary layer on both airfoil curves, fan at the sharp TE
Field[6] = BoundaryLayer;
Field[6].CurvesList = {5, 6};
Field[6].PointsList = {100+nPts};
Field[6].FanPointsList = {100+nPts};
Field[6].Size = blFirst;
Field[6].Ratio = blRatio;
Field[6].Thickness = blThick;
Field[6].Quads = 1;
Field[6].IntersectMetrics = 0;
BoundaryLayer Field = 6;

Field[7] = Min;
Field[7].FieldsList = {2, 3, 4, 5};
Background Field = 7;

Mesh.MeshSizeMin = hLE;
Mesh.MeshSizeMax = hFar;
Mesh.MeshSizeFromPoints = 0;
Mesh.MeshSizeFromCurvature = 30;
Mesh.MeshSizeExtendFromBoundary = 0;
Mesh.Algorithm = 6;           // Frontal-Delaunay
Mesh.RecombineAll = 0;
Mesh.Smoothing = 3;
Mesh.Optimize = 1;
Mesh.MshFileVersion = 2.2;
Mesh.Binary = 0;

// ---------- one-cell extrusion ----------
out[] = Extrude {0, 0, span} { Surface{1}; Layers{1}; Recombine; };
// out[0] = back face, out[1] = volume, out[2..] = sides in curve order:
// 1 bottom, 2 outlet, 3 top, 4 inlet, 5 airfoil upper, 6 airfoil lower

Physical Surface("inlet")        = {out[5]};
Physical Surface("outlet")       = {out[3]};
Physical Surface("farfield")     = {out[2], out[4]};
Physical Surface("airfoil")      = {out[6], out[7]};
Physical Surface("frontAndBack") = {1, out[0]};
Physical Volume("fluid")         = {out[1]};
