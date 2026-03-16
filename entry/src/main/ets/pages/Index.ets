import  getweatherUtil from "../viewmodel/getWeatherUtil"
import { WeatherModel } from "../viewmodel/WeatherModel"
import {  router } from "@kit.ArkUI"
import { cityView } from "../view/cityview"
import { ensureTable, readAll, saveBulk, deleteCode } from "../data/WeatherStore"
import { relationalStore } from "@kit.ArkData"


@Entry
@Component
struct Index {
  //天气城市代码集合
  @State cityCodeList:number[]=[]
  //天气名字集合
  @State cityNameList:string[]=[]
  @State cityWeatherList:Array<WeatherModel>=[]
  @State FoodCity:string=""
  //当前城市索引
  @State cityindex:number=0
  //加载状态和错误状态
  @State isLoading: boolean = false
  @State errorMessage: string = ""
  weatherTabController:TabsController=new TabsController()
  Homecontroller: TabsController = new TabsController()
  //Home的Tab
  @State HomeTabBarcurrentIndex: number = 0

  //数据库初始化操作
  @State tableNameWeather:string = 'weatherlist'
  store: relationalStore.RdbStore | null = null
  sqlCreateWeather: string = `CREATE TABLE IF NOT EXISTS ${this.tableNameWeather} (
         id INTEGER PRIMARY KEY AUTOINCREMENT,
         CityCode INTEGER
      )`
  //天气自定义按钮样式
  @Builder tabBuild(index:number){
    Circle({width:10,height:10}).fill(this.cityindex === index ?Color.White:Color.Grey).opacity(0.4)
  }
  onPageShow(): void {
    //天气操作
    let params=router.getParams()
    if(Object(router.getParams())["codes"]!=null) {
      this.cityCodeList = Object(router.getParams())["codes"];
      console.log('城市代码列表更新:', this.cityCodeList);
      //保存到数据库
      this.saveWeatherList()
      //重新加载天气数据
      this.initDate()
    }
  }
  async aboutToAppear(): Promise<void> {
    await ensureTable()
    const codes = await readAll()
    this.cityCodeList = []
    for (const c of codes) { this.cityCodeList.push(c) }
    this.initDate()
  }
  async initDate(){
    this.isLoading = true;
    this.errorMessage = "";
    
    try {
      this.cityWeatherList = [];
      this.cityNameList = [];
      console.log('开始获取天气数据，城市数量:', this.cityCodeList.length);
      
      let result:Array<WeatherModel>=await getweatherUtil.getWeathers(this.cityCodeList)
      console.log('天气数据获取完成，结果数量:', result.length);
      
      for(let i=0;i<result.length;i++){
        let ACityWeather = new WeatherModel(result[i].status,result[i].count,result[i].infocode,result[i].forecasts);
        this.cityWeatherList.push(ACityWeather)
        let cityName=result[i].forecasts[0].city
        this.cityNameList.push(cityName)
        console.log(`城市${i}: ${cityName}, 天气状态: ${result[i].status}`);
      }
      
      if (this.cityWeatherList.length === 0 && this.cityCodeList.length > 0) {
        this.errorMessage = "天气数据获取失败，请检查网络连接或稍后重试";
      }
      
    } catch (error) {
      console.error('天气数据获取异常:', error);
      this.errorMessage = "天气数据获取失败: " + (error.message || "未知错误") + "\n请检查模拟器网络设置";
    } finally {
      this.isLoading = false;
    }
    
    console.log('天气数据初始化完成:', this.cityWeatherList.length, '个城市');
  }

  // 获取数据库管理对象
  async getStoreInstance() {
    // 如果已经存在，直接返回
    if (this.store) {
      return this.store
    }
    // 获取操作数据库的管理对象(如果数据库文件不存在，会自动创建数据库文件)
    this.store = await relationalStore.getRdbStore(getContext(), {
      name: 'weather9.db',
      securityLevel: relationalStore.SecurityLevel.S1,
    })
    this.store.executeSql(this.sqlCreateWeather)
    return this.store
  }

  async saveWeatherList() {
    await saveBulk(this.cityCodeList)
  }
  async deleteCityCodeFromDB(code:number) {
    const store = await this.getStoreInstance();
    const predicates = new relationalStore.RdbPredicates(this.tableNameWeather);
    predicates.equalTo('CityCode', code);
    await store.delete(predicates);
  }

  build() {
    Column(){
      Column() {
        Row()
        {
          Button() {
            Image($r("app.media.add")).width(20).height(20)
          }
          .width(44)
          .height(44)
          .backgroundColor("#ffe9f4ff")
          .borderRadius(12)
          .onClick(()=>{
            router.push(({
              url:"pages/AddCityWeatherPage",
              params:{
                codes:this.cityCodeList,
                names:this.cityNameList
              }
            }))
          })
          .margin({ left: 16 })

          Button() {
            Image($r("app.media.info")).width(20).height(20)
          }
          .width(44)
          .height(44)
          .backgroundColor("#ffe9f4ff")
          .borderRadius(12)
          .onClick(()=>{
            router.push({
              url:"pages/NetworkTest"
            })
          })
          .margin({ left: 8 })

          Text(this.cityNameList[this.cityindex])
            .fontSize(28)
            .fontWeight(FontWeight.Medium)
            .fontColor("#222222")
            .margin({ left: 8 })

          Button() {
            Image($r("app.media.delete")).width(20).height(20)
          }
          .width(44)
          .height(44)
          .backgroundColor("#ffe9f4ff")
          .borderRadius(12)
          .onClick(() => {
            AlertDialog.show({
              title: '提示消息',
              message: `你确定要删除${this.cityNameList[this.cityindex]}吗`,
              autoCancel: true,
              alignment: DialogAlignment.Center,
              gridCount: 3,
              offset: { dx: 0, dy: 0 },
              primaryButton: {
                value: '确认',
                action: async () => {
                  const delCode:number = this.cityCodeList[this.cityindex];
                  this.cityNameList = this.cityNameList.filter((item) => item !== this.cityNameList[this.cityindex]);
                  this.cityCodeList = this.cityCodeList.filter((item) => item !== this.cityCodeList[this.cityindex]);
                  this.cityWeatherList = this.cityWeatherList.filter((item) => item !== this.cityWeatherList[this.cityindex]);
                  await deleteCode(delCode);
                  await this.initDate();
                  this.cityindex = Math.max(0, this.cityindex - 1);
                },
                fontColor: '#0f172a'
              },
              secondaryButton: {
                value: '取消',
                action: () => {},
                fontColor: '#64748b'
              },
            })})
          .margin({ right: 16 })
        }
        .width('100%')
        .height(64)
        .justifyContent(FlexAlign.SpaceBetween)
        .margin({bottom:10})
        // 加载状态显示
        if (this.isLoading) {
          Column() {
            LoadingProgress()
              .width(40)
              .height(40)
            Text('正在获取天气数据...')
              .fontSize(16)
              .fontColor('#666666')
              .margin({ top: 10 })
          }
          .width('100%')
          .height(200)
          .justifyContent(FlexAlign.Center)
        } else if (this.errorMessage) {
          // 错误状态显示
          Column() {
            Image($r("app.media.info"))
              .width(60)
              .height(60)
            Text(this.errorMessage)
              .fontSize(16)
              .fontColor('#ff4d4f')
              .textAlign(TextAlign.Center)
              .margin({ top: 10, left: 20, right: 20 })
            Button('重试')
              .margin({ top: 20 })
              .onClick(() => {
                this.initDate()
              })
          }
          .width('100%')
          .height(200)
          .justifyContent(FlexAlign.Center)
        } else if (this.cityWeatherList.length === 0) {
          // 空状态显示
          Column() {
            Image($r("app.media.add"))
              .width(60)
              .height(60)
            Text('暂无城市天气数据')
              .fontSize(16)
              .fontColor('#999999')
              .margin({ top: 10 })
            Text('请点击右上角+号添加城市')
              .fontSize(14)
              .fontColor('#999999')
          }
          .width('100%')
          .height(200)
          .justifyContent(FlexAlign.Center)
        } else {
          // 正常天气数据显示
          Tabs({barPosition:BarPosition.Start,controller:this.weatherTabController}){
            ForEach(this.cityWeatherList,(cityWeather:WeatherModel)=>{
              TabContent(){
                Column() {
                  Column() {
                    cityView({casts: cityWeather.forecasts[0].casts})
                  }
                  .width('95%')
                  .backgroundColor("#ffe9f4ff")
                  .borderRadius(16)
                  .padding(14)
                  .height('95%')
                }
              }.tabBar(this.tabBuild(this.cityWeatherList.findIndex(obj=>obj===cityWeather)))
              //findIndex寻找索引
            })
          }.backgroundColor("#ffe9f4ff").barWidth(50).barHeight(20).onChange((index:number)=>{
            this.cityindex=index
          })
        }

      }
      .width('100%')
      .height('100%')
    }

  }
}
