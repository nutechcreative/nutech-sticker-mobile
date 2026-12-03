import UIKit
import WebKit
import UniformTypeIdentifiers
import AVFoundation
import PhotosUI
import ImageIO
import SDWebImageWebPCoder
import SDWebImage
@main final class App: UIResponder, UIApplicationDelegate {
 var window: UIWindow?
 func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey:Any]?) -> Bool {
  SDImageCodersManager.shared.addCoder(SDImageWebPCoder.shared)
  let w = UIWindow(frame: UIScreen.main.bounds); w.rootViewController = Editor(); w.makeKeyAndVisible(); window=w; return true
 }
}
final class Editor: UIViewController, WKScriptMessageHandler, WKNavigationDelegate, WKUIDelegate, UIDocumentPickerDelegate, PHPickerViewControllerDelegate {
 var web: WKWebView!
 var pickingMotion=false
 var motionStart=0.0
 var motionLength=3.0
 var motionSpeed=1.0
 func chooseMotion(_ p:[String:Any]){motionStart=max(0,p["start"] as? Double ?? 0);motionLength=min(6,max(0.5,p["length"] as? Double ?? 3));motionSpeed=min(2,max(0.5,p["speed"] as? Double ?? 1));let sheet=UIAlertController(title:"Importar GIF ou vídeo",message:"Escolha a origem do arquivo.",preferredStyle:.actionSheet);sheet.addAction(UIAlertAction(title:"Galeria (Fotos)",style:.default){_ in self.openMotionGallery()});sheet.addAction(UIAlertAction(title:"Arquivos",style:.default){_ in self.openMotionFiles()});sheet.addAction(UIAlertAction(title:"Cancelar",style:.cancel));if let pop=sheet.popoverPresentationController{pop.sourceView=view;pop.sourceRect=CGRect(x:view.bounds.midX,y:view.bounds.midY,width:1,height:1);pop.permittedArrowDirections=[]};present(sheet,animated:true)}
 func openMotionFiles(){
  pickingMotion=true
  let picker=UIDocumentPickerViewController(forOpeningContentTypes:[.gif,.movie],asCopy:true)
  picker.delegate=self;picker.allowsMultipleSelection=false;present(picker,animated:true)
 }
 func openMotionGallery(){
  var config=PHPickerConfiguration()
  config.filter = .any(of:[.videos,.images])
  config.selectionLimit=1
  config.preferredAssetRepresentationMode = .current
  let picker=PHPickerViewController(configuration:config)
  picker.delegate=self
  present(picker,animated:true)
 }
 func picker(_ picker:PHPickerViewController,didFinishPicking results:[PHPickerResult]){
  picker.dismiss(animated:true)
  guard let provider=results.first?.itemProvider else{status("Importação cancelada.");return}
  let ids=provider.registeredTypeIdentifiers
  let type=ids.first{UTType($0)?.conforms(to:.gif)==true} ?? ids.first{UTType($0)?.conforms(to:.movie)==true}
  guard let type=type else{status("Selecione um GIF animado ou vídeo original. Para fotos, use Importar imagem.");return}
  status("Carregando mídia da galeria…")
  provider.loadFileRepresentation(forTypeIdentifier:type){url,error in
   guard let url=url else{DispatchQueue.main.async{self.status("Não foi possível carregar a mídia da galeria.")};return}
   let ext=UTType(type)?.preferredFilenameExtension ?? (url.pathExtension.isEmpty ? "mov":url.pathExtension)
   let temp=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension(ext)
   do{
    try FileManager.default.copyItem(at:url,to:temp)
    DispatchQueue.main.async{self.convertMotion(temp);try? FileManager.default.removeItem(at:temp)}
   }catch{DispatchQueue.main.async{self.status("Falha ao copiar mídia da galeria.")}}
  }
 }
 func sendMotion(_ data:Data){let encoded=data.base64EncodedString();web.evaluateJavaScript("window.nativeMotion('\(encoded)')",completionHandler:nil)}
 func chooseAudio(){pickingMotion=false;let picker=UIDocumentPickerViewController(forOpeningContentTypes:[.audio],asCopy:true);picker.delegate=self;picker.allowsMultipleSelection=false;present(picker,animated:true)}
 func documentPicker(_ controller: UIDocumentPickerViewController,didPickDocumentsAt urls:[URL]){guard let u=urls.first else{return};if pickingMotion {pickingMotion=false;convertMotion(u);return};let access=u.startAccessingSecurityScopedResource();defer{if access{u.stopAccessingSecurityScopedResource()}};do{let attrs=try FileManager.default.attributesOfItem(atPath:u.path);guard ((attrs[.size] as? NSNumber)?.intValue ?? Int.max) <= 20000000 else{status("Áudio maior que 20 MB.");return};let d=try Data(contentsOf:u);let mime=UTType(filenameExtension:u.pathExtension)?.preferredMIMEType ?? "audio/mpeg";let payload=["name":u.lastPathComponent,"mime":mime,"base64":d.base64EncodedString()];let j=try JSONSerialization.data(withJSONObject:payload);if let js=String(data:j,encoding:.utf8){web.evaluateJavaScript("window.nativeAudio(\(js))",completionHandler:nil)}}catch{status("Não foi possível importar o áudio.")}}
 func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController){status("Importação cancelada.")}
 override func viewDidLoad(){super.viewDidLoad();view.backgroundColor = .black;let cfg=WKWebViewConfiguration();cfg.userContentController.add(self,name:"nutech");web=WKWebView(frame:.zero,configuration:cfg);web.navigationDelegate=self;web.uiDelegate=self;web.translatesAutoresizingMaskIntoConstraints=false;view.addSubview(web);NSLayoutConstraint.activate([web.topAnchor.constraint(equalTo:view.safeAreaLayoutGuide.topAnchor),web.bottomAnchor.constraint(equalTo:view.safeAreaLayoutGuide.bottomAnchor),web.leadingAnchor.constraint(equalTo:view.leadingAnchor),web.trailingAnchor.constraint(equalTo:view.trailingAnchor)]);if let u=Bundle.main.url(forResource:"index",withExtension:"html"){web.loadFileURL(u,allowingReadAccessTo:u.deletingLastPathComponent())}}
 func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy)->Void){decisionHandler(navigationAction.request.url?.isFileURL == true ? .allow : .cancel)}
 func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
  let alert=UIAlertController(title:"Nutech",message:message,preferredStyle:.alert)
  alert.addAction(UIAlertAction(title:"OK",style:.default){_ in completionHandler()})
  guard presentedViewController == nil, view.window != nil else { completionHandler();return };present(alert,animated:true)
 }
 func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
  let alert=UIAlertController(title:"Nutech",message:message,preferredStyle:.alert)
  alert.addAction(UIAlertAction(title:"Cancelar",style:.cancel){_ in completionHandler(false)})
  alert.addAction(UIAlertAction(title:"Confirmar",style:.default){_ in completionHandler(true)})
  guard presentedViewController == nil, view.window != nil else { completionHandler(false);return };present(alert,animated:true)
 }
 func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String, defaultText: String?, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (String?) -> Void) {
  let alert=UIAlertController(title:"Nutech",message:prompt,preferredStyle:.alert)
  alert.addTextField { field in field.text=defaultText }
  alert.addAction(UIAlertAction(title:"Cancelar",style:.cancel){_ in completionHandler(nil)})
  alert.addAction(UIAlertAction(title:"Salvar",style:.default){[weak alert] _ in completionHandler(alert?.textFields?.first?.text)})
  guard presentedViewController == nil, view.window != nil else { completionHandler(nil);return };present(alert,animated:true)
 }
 func isAnimatedWebP(_ data:Data)->Bool {
  let bytes=[UInt8](data)
  guard bytes.count>=12,String(bytes:bytes[0..<4],encoding:.ascii)=="RIFF",String(bytes:bytes[8..<12],encoding:.ascii)=="WEBP" else{return false}
  var offset=12,count=0
  while offset+8<=bytes.count {
   let size=Int(bytes[offset+4]) | Int(bytes[offset+5])<<8 | Int(bytes[offset+6])<<16 | Int(bytes[offset+7])<<24
   guard size<=bytes.count-offset-8 else{return false}
   if String(bytes:bytes[offset..<offset+4],encoding:.ascii)=="ANMF"{count+=1}
   offset+=8+size+(size%2)
  }
  return count>1
 }
 func convertMotion(_ source:URL){
  let start=motionStart,length=motionLength,speed=motionSpeed
  status("Convertendo animação…")
  let access=source.startAccessingSecurityScopedResource()
  let local=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension(source.pathExtension)
  do {try FileManager.default.copyItem(at:source,to:local)}catch{if access{source.stopAccessingSecurityScopedResource()};status("Não foi possível ler o arquivo.");return}
  if access{source.stopAccessingSecurityScopedResource()}
  DispatchQueue.global(qos:.userInitiated).async {
   defer{try? FileManager.default.removeItem(at:local)}
   var frames=[SDImageFrame]()
   func square(_ image:CGImage)->UIImage {
    let f=UIGraphicsImageRendererFormat();f.scale=1;f.opaque=false
    let ratio=min(512.0/Double(image.width),512.0/Double(image.height))
    let w=Double(image.width)*ratio,h=Double(image.height)*ratio
    return UIGraphicsImageRenderer(size:CGSize(width:512,height:512),format:f).image{_ in UIImage(cgImage:image).draw(in:CGRect(x:(512-w)/2,y:(512-h)/2,width:w,height:h))}
   }
   if let src=CGImageSourceCreateWithURL(local as CFURL,nil), CGImageSourceGetCount(src)>1{
    var elapsed=0.0
    let stop=start+min(length,10*speed)
    for i in 0..<min(CGImageSourceGetCount(src),600){
     let props=CGImageSourceCopyPropertiesAtIndex(src,i,nil) as? [String:Any]
     let gif=props?[kCGImagePropertyGIFDictionary as String] as? [String:Any]
     let delay=max(0.02,(gif?[kCGImagePropertyGIFUnclampedDelayTime as String] as? Double) ?? (gif?[kCGImagePropertyGIFDelayTime as String] as? Double) ?? 0.1)
     let overlap=max(0,min(elapsed+delay,stop)-max(elapsed,start));elapsed+=delay
     if overlap>0,let cg=CGImageSourceCreateImageAtIndex(src,i,nil){frames.append(SDImageFrame(image:square(cg),duration:max(0.08,overlap/speed)))}
     if elapsed>=stop || frames.count>=90{break}
    }
   }else{
    let asset=AVURLAsset(url:local),duration=CMTimeGetSeconds(asset.duration)
    if duration.isFinite && duration>start{
     let end=min(duration,start+min(length,10*speed)),gen=AVAssetImageGenerator(asset:asset);gen.appliesPreferredTrackTransform=true;gen.maximumSize=CGSize(width:512,height:512);gen.requestedTimeToleranceBefore=CMTime(value:1,timescale:30);gen.requestedTimeToleranceAfter=CMTime(value:1,timescale:30)
     let n=min(90,max(2,Int(ceil((end-start)*12))))
     for i in 0..<n {let t=start+(end-start)*Double(i)/Double(n);if let cg=try? gen.copyCGImage(at:CMTime(seconds:t,preferredTimescale:600),actualTime:nil){frames.append(SDImageFrame(image:square(cg),duration:max(0.08,(end-start)/Double(n)/speed)))}}
    }
   }
   guard frames.count>1 else{DispatchQueue.main.async{self.status("Não foi possível extrair dois quadros. Tente outro trecho.")};return}
   var output:Data?
   for step in [1,2,3,4] {
    var sampled=[SDImageFrame]()
    for i in stride(from:0,to:frames.count,by:step){let d=frames[i..<min(i+step,frames.count)].reduce(0.0){$0+$1.duration};sampled.append(SDImageFrame(image:frames[i].image,duration:d))}
    guard sampled.count>1,let animation=SDImageCoderHelper.animatedImage(with:sampled) else{continue}
    for q in [0.75,0.5,0.3,0.15] {if let data=SDImageWebPCoder.shared.encodedData(with:animation,format:.webP,options:[.encodeCompressionQuality:q]),data.count<=512000,self.isAnimatedWebP(data) {output=data;break}}
    if output != nil {break}
   }
   DispatchQueue.main.async{if let d=output{self.sendMotion(d);self.status("Animação convertida. Confira a prévia e adicione ao pacote.")}else{self.status("Não foi possível gerar WebP com múltiplos quadros dentro de 500 KB. Escolha trecho menor.")}}
  }
 }
 func status(_ s:String){if let data=try? JSONEncoder().encode(s),let js=String(data:data,encoding:.utf8){web.evaluateJavaScript("nativeStatus(\(js))",completionHandler:nil)}}
 func userContentController(_ userContentController: WKUserContentController,didReceive message: WKScriptMessage){guard let body=message.body as? [String:Any] else{return};if body["action"] as? String == "pickMotion" {chooseMotion(body["data"] as? [String:Any] ?? [:]);return};if body["action"] as? String == "pickAudio" {chooseAudio();return};guard body["action"] as? String == "install",let payload=body["data"] as? [String:Any],let items=payload["items"] as? [String],let identifier=payload["id"] as? String,let name=payload["name"] as? String,let publisher=payload["author"] as? String,(3...30).contains(items.count) else{return};guard let url=URL(string:"whatsapp://stickerPack"),UIApplication.shared.canOpenURL(url) else{status("WhatsApp não encontrado.");return};let animated=payload["animated"] as? Bool ?? false;var stickers=[[String:Any]]();var tray:Data?;for item in items {guard let b64=item.split(separator:",",maxSplits:1).last,let data=Data(base64Encoded:String(b64)),let image=SDImageCodersManager.shared.decodedImage(with:data,options:[.decodeFirstFrameOnly:true]),image.cgImage?.width==512,image.cgImage?.height==512 else{status("Imagem inválida");return};var encoded:Data?;if animated {guard item.hasPrefix("data:image/webp"),data.count<=512000,self.isAnimatedWebP(data) else{status("WebP animado inválido.");return};encoded=data}else {for q in stride(from:0.95,through:0.05,by:-0.1){if let d=SDImageWebPCoder.shared.encodedData(with:image,format:.webP,options:[.encodeCompressionQuality:q]),d.count<=102400{encoded=d;break}}};guard let e=encoded else{status("Figurinha excede 100 KB");return};stickers.append(["image_data":e.base64EncodedString(),"emojis":["😀"]]);if tray==nil{let f=UIGraphicsImageRendererFormat();f.scale=1;f.opaque=false;tray=UIGraphicsImageRenderer(size:CGSize(width:96,height:96),format:f).pngData{_ in image.draw(in:CGRect(x:0,y:0,width:96,height:96))}}};guard let t=tray,t.count<=51200,let json=try? JSONSerialization.data(withJSONObject:["identifier":identifier,"name":name,"publisher":publisher,"tray_image":t.base64EncodedString(),"stickers":stickers,"animated_sticker_pack":animated]) else{status("Erro ao criar pacote");return};UIPasteboard.general.setItems([["net.whatsapp.third-party.sticker-pack":json]],options:[.localOnly:true,.expirationDate:Date().addingTimeInterval(60)]);UIApplication.shared.open(url,options:[:]){ok in self.status(ok ? "Confirme o pacote no WhatsApp." : "Não foi possível abrir o WhatsApp.")}}
}
