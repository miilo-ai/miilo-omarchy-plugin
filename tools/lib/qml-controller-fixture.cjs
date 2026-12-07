// Execute the authored QML JavaScript methods in portable CI. Native tests still
// own Qt bindings, Settings persistence, processes and visual behavior.
const fs=require('node:fs'),path=require('node:path'),vm=require('node:vm');
function methods(source){
 const output=[];
 for(const match of source.matchAll(/^    function [A-Za-z]+\(/gm)){
  let code='',found=false;
  for(const line of source.slice(match.index).split('\n')){
   code+=line+'\n';
   try{new vm.Script('('+code+')');found=true;break;}catch(error){if(!(error instanceof SyntaxError))throw error;}
  }
  if(!found)throw Error('Cannot parse authored controller method');
  output.push(code);
 }
 if(!output.length)throw Error('No controller methods found');
 return output.join('\n');
}
function controller(root){
 const folder=path.join(root,'ui/components/intake'),source=fs.readFileSync(path.join(folder,'InboxController.qml'),'utf8');
 const load=name=>{const ctx=vm.createContext({});vm.runInContext(fs.readFileSync(path.join(folder,name+'.js'),'utf8'),ctx);return ctx;};
 const calls=[],context=vm.createContext({Intake:load('IntakeState'),Decision:load('DecisionPolicy'),Endpoint:load('EndpointPolicy'),items:[],pendingDecision:null,stale:false,serial:0,connectionGeneration:0,commandArguments:[],retryArguments:[],mutating:false,message:'',error:'',active:false,transport:'socket',socketFile:'/synthetic/socket',endpoint:'https://factory.example',tokenFile:'/synthetic/token',unencryptedHttpEndpoint:'',handoffConfirmation:'click',confirmationExpiry:{restart(){}},refreshLater:{start(){}},decisionCompleted(){},tasksArrived(){}});
 context.root=context;context.config=context;
 let running=false;
 context.process={};Object.defineProperty(context.process,'running',{get:()=>running,set:value=>{if(value&&!running)calls.push(Array.from(context.commandArguments));running=value;}});
 for(const match of source.matchAll(/^    readonly property (?:bool|string) (\w+): (.+)$/gm)){
  const expression=new vm.Script(match[2]);Object.defineProperty(context,match[1],{get:()=>expression.runInContext(context)});
 }
 vm.runInContext(methods(source),context);
 return {context,calls};
}
module.exports={controller};
