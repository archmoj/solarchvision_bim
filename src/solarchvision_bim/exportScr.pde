void exportAutocadScript () {

  // See isFileOperationInProgress's own comment (globalFunctions.pde)
  // for why - bare statement (this function has only the one exit
  // point below, so nothing further to guard); cleared at this
  // function's own end.
  isFileOperationInProgress = true;

  String fileBasename = ProjectName;

  String scrFilename = Folder_Export3D + "/" + fileBasename + ".scr";

  PrintWriter scrOutput = createWriter(scrFilename);

  scrOutput.println("-osnap off");

  for (int f = 0; f < allFaces.nodes.length; f++) {

    if ((allFaces.nodes[f].length == 3) || (allFaces.nodes[f].length == 4)) {

      scrOutput.println("3dface");

      // getPhaseRatioScaledVertices(), not allPoints directly - see
      // that method's own comment on why a shrunk face needs its own
      // private, scaled coordinates rather than the shared point pool.
      float[][] faceVerts = allFaces.getPhaseRatioScaledVertices(f);

      for (int j = 0; j < faceVerts.length; j++) {

        float x = faceVerts[j][0];
        float y = faceVerts[j][1];
        float z = faceVerts[j][2];

        scrOutput.println(nf(x, 0, User3D.exporterPrecisionVertex) + "," + nf(y, 0, User3D.exporterPrecisionVertex) + "," + nf(z, 0, User3D.exporterPrecisionVertex));
      }
      scrOutput.println();
      scrOutput.println();
    }
  }

  for (int f = 0; f < allPolylines.nodes.length; f++) {

    scrOutput.println("line");

    for (int j = 0; j < allPolylines.nodes[f].length; j++) {

      float x = allPoints.getX(allPolylines.nodes[f][j]);
      float y = allPoints.getY(allPolylines.nodes[f][j]);
      float z = allPoints.getZ(allPolylines.nodes[f][j]);

      scrOutput.println(nf(x, 0, User3D.exporterPrecisionVertex) + "," + nf(y, 0, User3D.exporterPrecisionVertex) + "," + nf(z, 0, User3D.exporterPrecisionVertex));
    }

    if (allPolylines.getMaterial(f) == 1) {
      scrOutput.println("c");
    }
    else {
      scrOutput.println();
    }
  }

  scrOutput.println("zoom e");

  scrOutput.flush();
  scrOutput.close();

  println("End of scripting lines and meshes.");

  println("File created:" + scrFilename);

  isFileOperationInProgress = false;
}
