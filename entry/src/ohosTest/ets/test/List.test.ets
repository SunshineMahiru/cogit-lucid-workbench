import abilityTest from './Analysis.test';
import analyticsFlowTest from './UiFlow.test';
import noteTest from './Note.test';
import reviewTest from './Review.test';
import otherTest from './Other.test';
import predictionTest from './Prediction.test';
import claimTest from './Claim.test';
import modelTest from './Model.test';
import securityTest from './Security.test';
import planTest from './Plan.test';
import anchorTest from './Anchor.test';
import decisionTest from './Decision.test';
import actTest from './Act.test';
import runTest from './Run.test';
import statusTest from './Status.test';
import gateTest from './Gate.test';
import shapeExportTest from './ShapeExport.test';
import demoSeedTest from './DemoSeed.test';

export default function testsuite() {
  abilityTest();
  noteTest();
  reviewTest();
  otherTest();
  predictionTest();
  claimTest();
  modelTest();
  securityTest();
  planTest();
  anchorTest();
  decisionTest();
  actTest();
  runTest();
  statusTest();
  gateTest();
  analyticsFlowTest();
  shapeExportTest();
  demoSeedTest();
}
