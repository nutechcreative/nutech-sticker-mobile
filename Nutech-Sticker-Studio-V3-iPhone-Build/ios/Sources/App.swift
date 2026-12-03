import UIKit
import WebKit
import UniformTypeIdentifiers
import SDWebImageWebPCoder
import SDWebImage
@main final class App: UIResponder, UIApplicationDelegate {
 var window: UIWindow?
 func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey:Any]?) -> Bool {
  SDImageCodersManager.shared.addCoder(SDImageWebPCoder.shared)
  let w = UIWindow(frame: UIScreen.main.bounds); w.rootViewController = Editor(); w.makeKeyAndVisible(); window=w; return true
 }
}
final class Editor: UIViewController, WKScriptMessageHandler, WKNavigationDelegate, WKUIDelegate, UIDocumentPickerDelegate {
 var web: WKWebView!
 func chooseAudio(){let picker=UIDocumentPickerViewController(forOpeningContentTypes:[.audio],asCopy:true);picker.delegate=self;picker.allowsMultipleSelection=false;present(picker,animated:true)}
 func documentPicker(_ controller: UIDocumentPickerViewController,didPickDocumentsAt urls:[URL]){guard let u=urls.first else{return};let access=u.startAccessingSecurityScopedResource();defer{if access{u.stopAccessingSecurityScopedResource()}};do{let attrs=try FileManager.default.attributesOfItem(atPath:u.path);guard ((attrs[.size] as? NSNumber)?.intValue ?? Int.max) <= 20000000 else{status("Áudio maior que 20 MB.");return};let d=try Data(contentsOf:u);let mime=UTType(filenameExtension:u.pathExtension)?.preferredMIMEType ?? "audio/mpeg";let payload=["name":u.lastPathComponent,"mime":mime,"base64":d.base64EncodedString()];let j=try JSONSerialization.data(withJSONObject:payload);if let js=String(data:j,encoding:.utf8){web.evaluateJavaScript("window.nativeAudio(\(js))",completionHandler:nil)}}catch{status("Não foi possível importar o áudio.")}}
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
 func status(_ s:String){if let data=try? JSONEncoder().encode(s),let js=String(data:data,encoding:.utf8){web.evaluateJavaScript("nativeStatus(\(js))",completionHandler:nil)}}
 func userContentController(_ userContentController: WKUserContentController,didReceive message: WKScriptMessage){guard let body=message.body as? [String:Any] else{return};if body["action"] as? String == "pickAudio" {chooseAudio();return};guard body["action"] as? String == "install",let payload=body["data"] as? [String:Any],let items=payload["items"] as? [String],let identifier=payload["id"] as? String,let name=payload["name"] as? String,let publisher=payload["author"] as? String,(3...30).contains(items.count) else{return};guard let url=URL(string:"whatsapp://stickerPack"),UIApplication.shared.canOpenURL(url) else{status("WhatsApp não encontrado.");return};var stickers=[[String:Any]]();var tray:Data?;for item in items {guard let b64=item.split(separator:",",maxSplits:1).last,let data=Data(base64Encoded:String(b64)),let image=SDImageCodersManager.shared.decodedImage(with:data,options:nil),image.cgImage?.width==512,image.cgImage?.height==512 else{status("Imagem inválida");return};var encoded:Data?;for q in stride(from:0.95,through:0.05,by:-0.1){if let d=SDImageWebPCoder.shared.encodedData(with:image,format:.webP,options:[.encodeCompressionQuality:q]),d.count<=102400{encoded=d;break}};guard let e=encoded else{status("Figurinha excede 100 KB");return};stickers.append(["image_data":e.base64EncodedString(),"emojis":["😀"]]);if tray==nil{let f=UIGraphicsImageRendererFormat();f.scale=1;f.opaque=false;tray=UIGraphicsImageRenderer(size:CGSize(width:96,height:96),format:f).pngData{_ in image.draw(in:CGRect(x:0,y:0,width:96,height:96))}}};guard let t=tray,t.count<=51200,let json=try? JSONSerialization.data(withJSONObject:["identifier":identifier,"name":name,"publisher":publisher,"tray_image":t.base64EncodedString(),"stickers":stickers,"animated_sticker_pack":false]) else{status("Erro ao criar pacote");return};UIPasteboard.general.setItems([["net.whatsapp.third-party.sticker-pack":json]],options:[.localOnly:true,.expirationDate:Date().addingTimeInterval(60)]);UIApplication.shared.open(url,options:[:]){ok in self.status(ok ? "Confirme o pacote no WhatsApp." : "Não foi possível abrir o WhatsApp.")}}
}
