import '../core/network/api_client.dart';

class ErgonService {
  const ErgonService(this.api); final ApiClient api;
  Future<Map<String,dynamic>> dashboard()async{
    final tasks=await _safe('/api/ergon/tasks/');
    final expenses=await _safe('/api/ergon/expenses/');
    final advances=await _safe('/api/ergon/advances/');
    final resources=await _safe('/api/ergon/resource-allocations/');
    int count(List<Map<String,dynamic>> x,String status)=>x.where((e)=>'${e['status']}'.toLowerCase()==status).length;
    num amount(List<Map<String,dynamic>> x)=>x.fold<num>(0,(v,e)=>v+(num.tryParse('${e['amount']??e['total_amount']??0}')??0));
    final completed=count(tasks,'completed');
    final active=tasks.where((e)=>!['completed','cancelled','closed'].contains('${e['status']}'.toLowerCase())).length;
    final overdue=tasks.where((e)=>e['is_overdue']==true||'${e['status']}'.toLowerCase()=='overdue').length;
    return {'totalTasks':tasks.length,'activeTasks':active,'completedTasks':completed,'overdue':overdue,'totalExpenses':amount(expenses),'pendingApprovals':expenses.where((e)=>'${e['status']}'.toLowerCase().contains('pending')).length+advances.where((e)=>'${e['status']}'.toLowerCase().contains('pending')).length,'resourceUtilization':resources.isEmpty?0:(resources.fold<num>(0,(v,e)=>v+(num.tryParse('${e['utilization_percentage']??e['utilization']??0}')??0))/resources.length).round(),'budgetUtilization':expenses.isEmpty?0:((amount(expenses)/(amount(expenses)+amount(advances)==0?1:amount(expenses)+amount(advances)))*100).round()};
  }
  Future<List<Map<String,dynamic>>> tasks()=>_safe('/api/ergon/tasks/');
  Future<void> createTask(Map<String,dynamic> body)async=>api.post('/api/ergon/tasks/',body:body);
  Future<List<Map<String,dynamic>>> records(String resource)=>_safe('/api/ergon/$resource/');
  Future<void> createRecord(String resource,Map<String,dynamic> body)async=>api.post('/api/ergon/$resource/',body:body);
  Future<List<Map<String,dynamic>>> _safe(String path)async{try{final d=await api.get(path);dynamic value=d;if(value is Map&&value['data']!=null)value=value['data'];final r=value is List?value:value is Map&&value['results'] is List?value['results'] as List:const[];return r.whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList();}catch(_){return const[];}}
}
