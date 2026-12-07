// Live Streak-Free FFT, v1.0 (2026-12-07)
// Native DM Script: no Python, plugins or external packages.
// Radius/Order are controlled by draggable narrow ROIs in two line plots.
// The selected source area is copied once. Original pixels are never changed.
// Butterworth window: 1 / (1 + 0.414 * (r/(N*radius))^(2*order)).
// Same window convention as D. R. G. Mitchell's Streak-free FFT (2019):
// https://www.dmscripting.com/files/Streak-free_FFT.s
// ROI-slider approach documented by Mike Kundmann (2024):
// https://stackoverflow.com/a/78331655
// Implementation written independently for this tool.

class NJLiveStreakFreeFFT : UIFrame
{
    image sourceCopy, windowImage, fftImage;
    ImageDocument radiusDoc, orderDoc;
    ROI radiusHandle, orderHandle;
    TagGroup radiusField, orderField;
    number side, radiusValue, orderValue, busy, connected, closing;
    number pixelScaleX, pixelScaleY;
    string sourceName, unitX, unitY;

    void CalibrateFFT(object self, image target)
    {
        // Reciprocal calibration uses the actual square crop, not the parent size.
        target.ImageSetDimensionCalibration(0, floor(side/2), 1/(side*pixelScaleX), "1/"+unitX, 1);
        target.ImageSetDimensionCalibration(1, floor(side/2), 1/(side*pixelScaleY), "1/"+unitY, 1);
        target.SetNumberNote("Live FFT:Zero Radius", radiusValue);
        target.SetNumberNote("Live FFT:Butterworth Order", orderValue);
        target.SetNumberNote("Live FFT:Square side (pixels)", side);
        target.SetStringNote("Live FFT:Source", sourceName);
    }

    void Recompute(object self)
    {
        // Called by ROI-change events while dragging. Reuse one FFT image.
        windowImage = 1/(1+0.414*(iradius/(side*radiusValue))**(2*orderValue));
        image weighted = sourceCopy*windowImage;
        compleximage nextFFT = realfft(weighted);
        ConvertToPackedComplex(nextFFT);
        fftImage = nextFFT;
        self.CalibrateFFT(fftImage);
        SetName(fftImage, "Live FFT | R="+radiusValue+" | Order="+orderValue);
    }

    void ApplyParameters(object self, number radiusIn, number orderIn)
    {
        if(busy || closing) return;
        radiusIn = round(max(0.2,min(0.8,radiusIn))*1000)/1000;
        orderIn = round(max(5,min(15,orderIn)));
        if(radiusIn==radiusValue && orderIn==orderValue) return;
        busy=1;
        radiusValue=radiusIn;
        orderValue=orderIn;
        radiusField.DLGValue(radiusValue);
        orderField.DLGValue(orderValue);
        number rp=round((radiusValue-0.2)*1000);
        number op=(orderValue-5)*10;
        radiusHandle.ROISetRange(rp,rp+10);
        orderHandle.ROISetRange(op,op+2);
        self.Recompute();
        radiusDoc.ImageDocumentClean();
        orderDoc.ImageDocumentClean();
        busy=0;
    }

    void RadiusDragged(object self, ROI changed)
    {
        if(busy || closing) return;
        number left,right;
        changed.ROIGetRange(left,right);
        self.ApplyParameters(0.2+left/1000,orderValue);
    }

    void OrderDragged(object self, ROI changed)
    {
        if(busy || closing) return;
        number left,right;
        changed.ROIGetRange(left,right);
        self.ApplyParameters(radiusValue,5+left/10);
    }

    void RadiusTyped(object self, TagGroup field)
    {
        self.ApplyParameters(field.DLGGetValue(),orderValue);
    }

    void OrderTyped(object self, TagGroup field)
    {
        self.ApplyParameters(radiusValue,field.DLGGetValue());
    }

    void ResetParameters(object self)
    {
        self.ApplyParameters(0.4,12);
    }

    void ShowControls(object self)
    {
        radiusDoc.ImageDocumentShow();
        orderDoc.ImageDocumentShow();
        ShowImage(fftImage);
    }

    void ShowWindow(object self)
    {
        SetName(windowImage,"Live Butterworth window (white=kept, black=suppressed)");
        ShowImage(windowImage);
    }

    void ShowOriginalFFT(object self)
    {
        compleximage originalFFT=realfft(sourceCopy);
        ConvertToPackedComplex(originalFFT);
        self.CalibrateFFT(originalFFT);
        originalFFT.SetNumberNote("Live FFT:Window applied",0);
        SetName(originalFFT,"Unfiltered FFT | "+sourceName);
        ShowImage(originalFFT);
    }

    void KeepFFT(object self)
    {
        // Arithmetic creates a separate image; later dragging cannot change it.
        image kept=fftImage*1;
        self.CalibrateFFT(kept);
        kept.SetNumberNote("Live FFT:Window applied",1);
        SetName(kept,"Saved FFT | R="+radiusValue+" | Order="+orderValue);
        ShowImage(kept);
    }

    number AboutToCloseDocument(object self, number verify)
    {
        closing=1;
        if(connected)
        {
            DisconnectObject(radiusHandle.ROIGetID(),"changed","NJRadius");
            DisconnectObject(orderHandle.ROIGetID(),"changed","NJOrder");
            connected=0;
        }
        // Keep FFT/window results, close only the two disposable control plots.
        radiusDoc.ImageDocumentClose(0);
        orderDoc.ImageDocumentClose(0);
        return 0;
    }

    object Start(object self, image input)
    {
        busy=1; connected=0; closing=0;
        radiusValue=0.4; orderValue=12;
        sourceName=GetName(input);
        number ox,oy;
        input.ImageGetDimensionCalibration(0,ox,pixelScaleX,unitX,0);
        input.ImageGetDimensionCalibration(1,oy,pixelScaleY,unitY,0);
        if(pixelScaleX==0) pixelScaleX=1;
        if(pixelScaleY==0) pixelScaleY=1;
        image selected:=input[];
        number sx,sy;
        GetSize(selected,sx,sy);
        // An even side keeps the FFT origin unambiguous in this implementation.
        side=2*floor(min(sx,sy)/2);
        if(side<8) Throw("Select a 2D real image or an ROI at least 8 pixels across.");
        number top=floor((sy-side)/2), left=floor((sx-side)/2);
        sourceCopy=RealImage("Live FFT source copy",4,side,side);
        sourceCopy=selected[top,left,top+side,left+side];
        windowImage=RealImage("Live Butterworth window",4,side,side);
        compleximage initialFFT=realfft(sourceCopy);
        ConvertToPackedComplex(initialFFT);
        fftImage:=initialFFT;

        TagGroup items;
        TagGroup spec=DLGCreateDialog("Live Streak-Free FFT",items);
        items.DLGAddElement(DLGCreateLabel("Drag the narrow band in either control plot."));
        items.DLGAddElement(DLGCreateLabel("Source locked: "+side+" x "+side+" pixels"));
        radiusField=DLGCreateRealField(radiusValue,8,4).DLGChangedMethod("RadiusTyped");
        orderField=DLGCreateIntegerField(orderValue,8).DLGChangedMethod("OrderTyped");
        items.DLGAddElement(DLGGroupItems(DLGCreateLabel("Zero Radius (0.20-0.80)"),radiusField).DLGTableLayout(1,2,0));
        items.DLGAddElement(DLGGroupItems(DLGCreateLabel("B'Worth Order (5-15)"),orderField).DLGTableLayout(1,2,0));
        items.DLGAddElement(DLGCreatePushButton("Reset: 0.4 / 12","ResetParameters"));
        items.DLGAddElement(DLGCreatePushButton("Show controls / FFT","ShowControls"));
        items.DLGAddElement(DLGCreatePushButton("Show window","ShowWindow"));
        items.DLGAddElement(DLGCreatePushButton("Unfiltered FFT for comparison","ShowOriginalFFT"));
        items.DLGAddElement(DLGCreatePushButton("Keep a separate FFT copy","KeepFFT"));
        items.DLGAddElement(DLGCreateLabel("Typed values: press Tab to apply. Close panel to stop."));
        self.super.Init(spec);

        image radiusTrack=RealImage("Radius: drag the vertical band",4,602);
        radiusTrack=0.5;
        SetName(radiusTrack,"Zero Radius: drag the vertical band");
        radiusTrack.ImageSetDimensionCalibration(0,-200,0.001,"",1);
        radiusDoc=NewImageDocument("Zero Radius: drag band | 0.20 to 0.80");
        ImageDisplay rd=radiusDoc.ImageDocumentAddImageDisplay(radiusTrack,3);
        rd.LinePlotImageDisplaySetDoAutoSurvey(0,0);
        rd.LinePlotImageDisplaySetContrastLimits(0,1);
        radiusHandle=NewROI();
        radiusHandle.ROISetRange(200,210);
        radiusHandle.ROISetName("Radius");
        radiusHandle.ROISetLabel(" ");
        radiusHandle.ROISetResizable(0);
        radiusHandle.ROISetMoveable(1);
        radiusHandle.ROISetDeletable(0);
        radiusHandle.ROISetVolatile(0);
        rd.ImageDisplayAddROI(radiusHandle);
        rd.ImageDisplaySetROISelected(radiusHandle,1);

        image orderTrack=RealImage("Order: drag the vertical band",4,102);
        orderTrack=0.5;
        SetName(orderTrack,"Butterworth Order: drag the vertical band");
        orderTrack.ImageSetDimensionCalibration(0,-50,0.1,"",1);
        orderDoc=NewImageDocument("Butterworth Order: drag band | 5 to 15");
        ImageDisplay od=orderDoc.ImageDocumentAddImageDisplay(orderTrack,3);
        od.LinePlotImageDisplaySetDoAutoSurvey(0,0);
        od.LinePlotImageDisplaySetContrastLimits(0,1);
        orderHandle=NewROI();
        orderHandle.ROISetRange(70,72);
        orderHandle.ROISetName("Order");
        orderHandle.ROISetLabel(" ");
        orderHandle.ROISetResizable(0);
        orderHandle.ROISetMoveable(1);
        orderHandle.ROISetDeletable(0);
        orderHandle.ROISetVolatile(0);
        od.ImageDisplayAddROI(orderHandle);
        od.ImageDisplaySetROISelected(orderHandle,1);

        self.Recompute();
        ShowImage(fftImage);
        radiusDoc.ImageDocumentShowAtRect(50,20,220,620);
        orderDoc.ImageDocumentShowAtRect(240,20,410,620);
        radiusDoc.ImageDocumentClean();
        orderDoc.ImageDocumentClean();
        ConnectObject(radiusHandle.ROIGetID(),"changed","NJRadius",self,"RadiusDragged");
        ConnectObject(orderHandle.ROIGetID(),"changed","NJOrder",self,"OrderDragged");
        connected=1;
        self.Display("Live Streak-Free FFT");
        self.GetFrameWindow().WindowSetFramePosition(1040,100);
        busy=0;
        return self;
    }
}

void NJStartLiveFFT()
{
    if(CountDocumentWindowsOfType(5)<1)
    {
        ShowAlert("Open a real-space TEM/STEM image first, then run this script.",2);
        return;
    }
    image source:=GetFrontImage();
    if(ImageIsDataTypeComplex(source))
    {
        ShowAlert("Select the original TEM/STEM image, not an FFT.",2);
        return;
    }
    number sx,sy;
    GetSize(source,sx,sy);
    if(sy<2)
    {
        ShowAlert("Select the original 2D TEM/STEM image, not a control plot.",2);
        return;
    }
    object panel=Alloc(NJLiveStreakFreeFFT).Start(source);
}

NJStartLiveFFT();
